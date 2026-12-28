
<?php

// =====================================
// KONFIGURASI MIDTRANS SANDBOX
// =====================================

function midtransConfig(): array
{
    $path = 'C:/xampp8512/etc/kantin_midtrans.php';

    if (!is_readable($path)) {
        fail('Konfigurasi Midtrans belum tersedia.', 503);
    }

    $config = require $path;

    if (
        !is_array($config) ||
        empty($config['server_key']) ||
        $config['server_key'] === 'ISI_SERVER_KEY_SANDBOX'
    ) {
        fail('Server Key Midtrans belum diatur.', 503);
    }

    return $config;
}


// =====================================
// REQUEST KE MIDTRANS
// =====================================

function midtransRequest(
    string $method,
    string $url,
    ?array $payload = null
): array {

    $config = midtransConfig();

    $curl = curl_init($url);

    curl_setopt_array($curl, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CUSTOMREQUEST => $method,
        CURLOPT_USERPWD => $config['server_key'] . ':',
        CURLOPT_HTTPAUTH => CURLAUTH_BASIC,
        CURLOPT_CONNECTTIMEOUT => 5,
        CURLOPT_TIMEOUT => 15,
        CURLOPT_SSL_VERIFYPEER => true,
        CURLOPT_SSL_VERIFYHOST => 2,
        CURLOPT_HTTPHEADER => [
            'Accept: application/json',
            'Content-Type: application/json'
        ]
    ]);

    if ($payload !== null) {
        curl_setopt(
            $curl,
            CURLOPT_POSTFIELDS,
            json_encode($payload, JSON_THROW_ON_ERROR)
        );
    }

    $raw = curl_exec($curl);

    $httpCode = curl_getinfo(
        $curl,
        CURLINFO_HTTP_CODE
    );

    curl_close($curl);

    if ($raw === false) {
        throw new RuntimeException(
            'Koneksi Midtrans gagal.'
        );
    }

    $data = json_decode($raw, true);

    if (!is_array($data)) {
        throw new RuntimeException(
            'Respons Midtrans tidak valid.'
        );
    }

    return [
        'http_code' => $httpCode,
        'data' => $data
    ];
}


// =====================================
// GET PAYMENT
// =====================================

function getPaymentByOrder(int $orderId): array
{
    $payment = query("
        SELECT
            order_id,
            payment_code,
            payment_method,
            payment_channel,
            amount,
            cash_received,
            change_amount,
            status,
            provider_status,
            snap_redirect_url,
            paid_at,
            expired_at
        FROM payments
        WHERE order_id = ?
    ", [$orderId])->fetch();

    if (!$payment) {
        fail('Pembayaran tidak ditemukan.', 404);
    }

    $payment['order_id'] = (int) $payment['order_id'];
    $payment['amount'] = (float) $payment['amount'];

    foreach (['cash_received', 'change_amount'] as $field) {
        if ($payment[$field] !== null) {
            $payment[$field] = (float) $payment[$field];
        }
    }

    return $payment;
}


// =====================================
// LOCK ORDER DAN PAYMENT
// =====================================

function lockOrderPayment(PDO $pdo, int $orderId): array
{
    $order = query("
        SELECT id, user_id, customer_name, total
        FROM orders
        WHERE id = ?
        AND checkout_key IS NOT NULL
        FOR UPDATE
    ", [$orderId])->fetch();

    if (!$order) {
        orderAbort($pdo, 'Pesanan tidak ditemukan.', 404);
    }

    $payment = query("
        SELECT *
        FROM payments
        WHERE order_id = ?
        FOR UPDATE
    ", [$orderId])->fetch();

    if (!$payment) {
        orderAbort($pdo, 'Tagihan tidak ditemukan.', 404);
    }

    return [$order, $payment];
}


// =====================================
// TERUSKAN PESANAN KE STAND
// =====================================

function releasePaidOrder(int $orderId): void
{
    query("
        UPDATE stand_orders
        SET status = 'pending'
        WHERE order_id = ?
        AND status = 'waiting_payment'
    ", [$orderId]);

    query("
        UPDATE orders
        SET payment_status = 'Sudah Dibayar',
            status = 'Menunggu diproses'
        WHERE id = ?
    ", [$orderId]);
}

function expireMidtransOrder(
    PDO $pdo,
    int $orderId,
    array $remote
): void {

    // Fungsi ini dipanggil di dalam transaksi
    // setelah order dan payment dikunci.

    $stands = query("
        SELECT id, status
        FROM stand_orders
        WHERE order_id = ?
        FOR UPDATE
    ", [$orderId])->fetchAll();

    if (!$stands) {
        orderAbort(
            $pdo,
            'Data stand pesanan tidak ditemukan.',
            409
        );
    }

    foreach ($stands as $stand) {
        if ($stand['status'] !== 'waiting_payment') {
            orderAbort(
                $pdo,
                'Status stand perlu diperiksa admin.',
                409
            );
        }
    }

    // Ambil jumlah stok yang sebelumnya direservasi.

    $items = query("
        SELECT
            menu_item_id,
            SUM(reserved_qty) AS quantity
        FROM order_items
        WHERE order_id = ?
        AND reserved_qty > 0
        GROUP BY menu_item_id
        ORDER BY menu_item_id
    ", [$orderId])->fetchAll();

    // Kembalikan stok produk.

    foreach ($items as $item) {

        $updated = query("
            UPDATE menu_items
            SET stock = stock + ?
            WHERE id = ?
            AND stock IS NOT NULL
        ", [
            (int) $item['quantity'],
            $item['menu_item_id']
        ]);

        if ($updated->rowCount() !== 1) {
            orderAbort(
                $pdo,
                'Stok produk perlu diperiksa admin.',
                409
            );
        }
    }

    // Kosongkan reservasi agar tidak dikembalikan dua kali.

    query("
        UPDATE order_items
        SET reserved_qty = 0
        WHERE order_id = ?
        AND reserved_qty > 0
    ", [$orderId]);

    // Batalkan pesanan masing-masing stand.

    query("
        UPDATE stand_orders
        SET status = 'cancelled'
        WHERE order_id = ?
        AND status = 'waiting_payment'
    ", [$orderId]);

    // Batalkan pesanan utama.

    query("
        UPDATE orders
        SET status = 'Dibatalkan'
        WHERE id = ?
    ", [$orderId]);

    // Perbarui pembayaran dan hapus URL lama.

    query("
        UPDATE payments
        SET
            status = 'expired',
            provider_status = 'expire',
            provider_reference = ?,
            payment_channel = ?,
            expired_at = NOW(),
            snap_token = NULL,
            snap_redirect_url = NULL
        WHERE order_id = ?
        AND status = 'pending'
    ", [
        $remote['transaction_id'] ?? null,
        $remote['payment_type'] ?? null,
        $orderId
    ]);
}


// =====================================
// SINKRONISASI STATUS MIDTRANS
// =====================================

function syncMidtransPayment(
    PDO $pdo,
    int $orderId,
    ?string $transactionId = null
): array {

    // Ambil identitas transaksi dari database.

    $local = query("
        SELECT payment_code, payment_method
        FROM payments
        WHERE order_id = ?
    ", [$orderId])->fetch();

    if (!$local || $local['payment_method'] !== 'midtrans') {
        fail('Pembayaran online tidak ditemukan.', 404);
    }

    $reference = $transactionId ?? $local['payment_code'];

    // Verifikasi langsung ke server Midtrans.

    $result = midtransRequest(
        'GET',
        'https://api.sandbox.midtrans.com/v2/'
        . rawurlencode($reference)
        . '/status'
    );

    $remote = $result['data'];
        error_log('MIDTRANS HTTP: ' . $result['http_code']);

    error_log('MIDTRANS STATUS CODE: ' .
        ($remote['status_code'] ?? '-'));

    error_log('MIDTRANS MESSAGE: ' .
        ($remote['status_message'] ?? '-'));

    error_log('MIDTRANS TRANSACTION STATUS: ' .
        ($remote['transaction_status'] ?? '-'));

    if (
        $result['http_code'] === 404 ||
        (string) ($remote['status_code'] ?? '') === '404'
    ) {
        return getPaymentByOrder($orderId);
    }

    if (
        $result['http_code'] !== 200 ||
        empty($remote['transaction_status'])
    ) {
        fail('Gagal memeriksa status Midtrans.', 502);
    }

    $pdo->beginTransaction();

    [$order, $payment] = lockOrderPayment(
        $pdo, $orderId
    );

    // Pastikan transaksi benar-benar milik pesanan ini.

    $gross = (string) ($remote['gross_amount'] ?? '');

    if (
        ($remote['order_id'] ?? '') !== $payment['payment_code'] ||
        !preg_match('/^\d{1,10}(\.0{1,2})?$/D', $gross) ||
        (int) $gross !== (int) $payment['amount'] ||
        (int) $payment['amount'] !== (int) $order['total'] ||
        ($remote['currency'] ?? 'IDR') !== 'IDR'
    ) {
        orderAbort(
            $pdo,
            'Identitas atau nominal transaksi tidak sesuai.',
            409
        );
    }

    $status = $remote['transaction_status'];
    $fraud = $remote['fraud_status'] ?? null;

    $isPaid =
        (
            $status === 'settlement' &&
            ($fraud === null || $fraud === 'accept')
        ) ||
        (
            $status === 'capture' &&
            $fraud === 'accept'
        );

    // Notifikasi berulang tidak memproses pesanan dua kali.

    if ($payment['status'] === 'paid') {

        if (in_array($status, [
            'refund', 'partial_refund', 'chargeback',
            'partial_chargeback', 'deny'
        ], true)) {
            error_log(
                'Midtrans: transaksi lunas perlu rekonsiliasi. Order '
                . $orderId
            );
        }

        $pdo->commit();

        return getPaymentByOrder($orderId);
    }

    if ($payment['status'] === 'expired') {

    if ($isPaid) {
        error_log(
            'Midtrans: pembayaran masuk setelah expired. Order '
            . $orderId
        );

        orderAbort(
            $pdo,
            'Pembayaran perlu direkonsiliasi oleh admin.',
            409
        );
    }

    $pdo->commit();

    return getPaymentByOrder($orderId);
}

    if ($payment['status'] !== 'pending') {
        orderAbort(
            $pdo,
            'Status pembayaran perlu diperiksa admin.',
            409
        );
    }

    if ($isPaid) {

        $remoteId = $remote['transaction_id'] ?? '';

        if (!is_string($remoteId) || $remoteId === '') {
            orderAbort(
                $pdo,
                'Identitas transaksi Midtrans tidak valid.',
                502
            );
        }

        query("
            UPDATE payments
            SET
                status = 'paid',
                provider = 'midtrans',
                provider_status = ?,
                provider_reference = ?,
                payment_channel = ?,
                paid_at = NOW()
            WHERE order_id = ?
            AND status = 'pending'
        ", [
            $status,
            $remoteId,
            $remote['payment_type'] ?? null,
            $orderId
        ]);

        releasePaidOrder($orderId);

        } elseif (
            $status === 'expire' &&
            $transactionId === null
        ) {

            expireMidtransOrder(
                $pdo,
                $orderId,
                $remote
            );

        } else {

            // Simpan status provider.
            // Jangan melepas stok hanya karena satu percobaan gagal.


        query("
            UPDATE payments
            SET provider_status = ?,
                payment_channel = ?
            WHERE order_id = ?
            AND status = 'pending'
        ", [
            $status,
            $remote['payment_type'] ?? null,
            $orderId
        ]);
    }

    $pdo->commit();

    return getPaymentByOrder($orderId);
}


// =====================================
// WEBHOOK MIDTRANS
// =====================================

function handleMidtransWebhook(
    PDO $pdo,
    array $input
): void {

    $config = midtransConfig();

    $code = $input['order_id'] ?? '';
    $statusCode = $input['status_code'] ?? '';
    $amount = $input['gross_amount'] ?? '';
    $signature = $input['signature_key'] ?? '';
    $transactionId = $input['transaction_id'] ?? null;

    $secret = $config['signature_secret'] ?? '';

    if (
        !$secret ||
        $secret === 'ISI_SIGNATURE_SECRET_KEY_SANDBOX'
    ) {
        fail('Signature Secret Key belum diatur.', 503);
    }

    if (
        !is_string($code) ||
        !is_string($statusCode) ||
        !is_string($amount) ||
        !is_string($signature) ||
        !preg_match('/^[a-zA-Z0-9_-]{1,50}$/D', $code)
    ) {
        fail('Data webhook tidak valid.', 400);
    }

    $expected = hash(
        'sha512',
        $code . $statusCode . $amount . $secret
    );

    if (!hash_equals($expected, $signature)) {
        fail('Signature webhook tidak valid.', 403);
    }

    $payment = query("
        SELECT order_id
        FROM payments
        WHERE payment_code = ?
        AND payment_method = 'midtrans'
    ", [$code])->fetch();

    if (!$payment) {
        fail('Transaksi tidak ditemukan.', 404);
    }

    // Cek status terbaru berdasarkan order ID terlebih dahulu.

    syncMidtransPayment(
        $pdo,
        (int) $payment['order_id']
    );

    // Gunakan transaction ID untuk metode yang membutuhkannya.

    if (
        is_string($transactionId) &&
        $transactionId !== ''
    ) {
        $current = getPaymentByOrder(
            (int) $payment['order_id']
        );

        if ($current['status'] === 'pending') {
            syncMidtransPayment(
                $pdo,
                (int) $payment['order_id'],
                $transactionId
            );
        }
    }

    response(['message' => 'Webhook diterima.']);
}


// =====================================
// HANDLE API PEMBAYARAN
// =====================================

function handlePayments(
    PDO $pdo,
    string $action,
    array $input,
    array $user
): void {

    $actions = [
        'admin_get_pending_payments',
        'admin_confirm_cash',
        'customer_create_snap',
        'customer_check_payment'
    ];

    if (!in_array($action, $actions, true)) {
        return;
    }


    // =====================================
    // ADMIN - DAFTAR TAGIHAN CASH
    // =====================================

    if ($action === 'admin_get_pending_payments') {

        adminOnly($user);

        $payments = query("
            SELECT
                o.id AS order_id,
                o.code,
                o.customer_name,
                o.nim,
                o.created_at,
                p.payment_code,
                p.amount,
                p.status
            FROM payments p
            INNER JOIN orders o ON o.id = p.order_id
            WHERE p.status = 'pending'
            AND p.payment_method = 'cash'
            ORDER BY o.id DESC
        ")->fetchAll();

        response($payments);
    }


    // =====================================
    // VALIDASI ORDER ID
    // =====================================

    $orderId = filter_var(
        $input['order_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    if (!$orderId || $orderId < 1) {
        fail('ID pesanan tidak valid.', 400);
    }


    // =====================================
    // ADMIN - KONFIRMASI CASH
    // =====================================

    if ($action === 'admin_confirm_cash') {

        adminOnly($user);

        $cash = filter_var(
            $input['cash_received'] ?? null,
            FILTER_VALIDATE_INT,
            [
                'options' => [
                    'min_range' => 1,
                    'max_range' => 9999999999
                ]
            ]
        );

        if ($cash === false) {
            fail('Nominal uang tidak valid.', 400);
        }

        $pdo->beginTransaction();

        [$order, $payment] = lockOrderPayment(
            $pdo, $orderId
        );

        if ($payment['payment_method'] !== 'cash') {
            orderAbort(
                $pdo,
                'Bukan pembayaran tunai.',
                400
            );
        }

        if ($payment['status'] === 'paid') {
            $pdo->commit();
            response(getPaymentByOrder($orderId));
        }

        if ($payment['status'] !== 'pending') {
            orderAbort(
                $pdo,
                'Pembayaran tidak dapat dikonfirmasi.',
                409
            );
        }

        $total = (int) $payment['amount'];

        if ($total !== (int) $order['total']) {
            orderAbort($pdo, 'Nominal tagihan tidak sesuai.', 409);
        }

        if ($cash < $total) {
            orderAbort(
                $pdo,
                'Uang pembayaran masih kurang.',
                400
            );
        }

        $change = $cash - $total;

        query("
            UPDATE payments
            SET
                status = 'paid',
                payment_channel = 'cash',
                cash_received = ?,
                change_amount = ?,
                confirmed_by = ?,
                paid_at = NOW()
            WHERE order_id = ?
        ", [
            $cash,
            $change,
            $user['id'],
            $orderId
        ]);

        releasePaidOrder($orderId);

        $pdo->commit();

        response(getPaymentByOrder($orderId));
    }


    // =====================================
    // VALIDASI KEPEMILIKAN PEMBELI
    // =====================================

    if ($user['role'] !== 'mahasiswa') {
        fail('Akses khusus pembeli.', 403);
    }

    $owned = query("
        SELECT id
        FROM orders
        WHERE id = ?
        AND user_id = ?
        AND checkout_key IS NOT NULL
    ", [$orderId, $user['id']])->fetch();

    if (!$owned) {
        fail('Pesanan tidak ditemukan.', 404);
    }


    // =====================================
    // CUSTOMER - CREATE SNAP
    // =====================================

    if ($action === 'customer_create_snap') {

        midtransConfig();

        $pdo->beginTransaction();

        [$order, $payment] = lockOrderPayment(
            $pdo, $orderId
        );

        if (
            (int) $order['user_id'] !== (int) $user['id'] ||
            $payment['payment_method'] !== 'midtrans' ||
            $payment['status'] !== 'pending'
        ) {
            orderAbort(
                $pdo,
                'Pesanan tidak dapat dibayar online.',
                409
            );
        }

        // Gunakan URL pembayaran yang sudah dibuat.

        if (!empty($payment['snap_redirect_url'])) {
            $pdo->commit();
            response(getPaymentByOrder($orderId));
        }

        if (
            (int) $payment['amount'] < 1 ||
            (int) $payment['amount'] !== (int) $order['total']
        ) {
            orderAbort($pdo, 'Nominal tagihan tidak valid.', 409);
        }

        $payload = [
            'transaction_details' => [
                'order_id' => $payment['payment_code'],
                'gross_amount' => (int) $payment['amount']
            ],
            'customer_details' => [
                'first_name' => $order['customer_name']
            ]
        ];

        $result = midtransRequest(
            'POST',
            'https://app.sandbox.midtrans.com/snap/v1/transactions',
            $payload
        );

        $data = $result['data'];

        if (
            !in_array($result['http_code'], [200, 201], true) ||
            empty($data['token']) ||
            empty($data['redirect_url']) ||
            parse_url($data['redirect_url'], PHP_URL_SCHEME) !== 'https' ||
            parse_url($data['redirect_url'], PHP_URL_HOST)
                !== 'app.sandbox.midtrans.com'
        ) {
            orderAbort(
                $pdo,
                'Gagal membuat halaman pembayaran Midtrans.',
                502
            );
        }

        query("
            UPDATE payments
            SET
                provider = 'midtrans',
                snap_token = ?,
                snap_redirect_url = ?
            WHERE order_id = ?
        ", [
            $data['token'],
            $data['redirect_url'],
            $orderId
        ]);

        $pdo->commit();

        response(getPaymentByOrder($orderId));
    }


    // =====================================
    // CUSTOMER - CHECK PAYMENT
    // =====================================

    if ($action === 'customer_check_payment') {

        $payment = getPaymentByOrder($orderId);

        if ($payment['payment_method'] === 'midtrans') {

            response(
                syncMidtransPayment($pdo, $orderId)
            );
        }

        response($payment);
    }
}
