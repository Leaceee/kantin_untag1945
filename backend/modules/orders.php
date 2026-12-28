
<?php

// =====================================
// VALIDASI TEKS
// =====================================

function orderText($value, int $max, bool $required = true): string
{
    if (!is_string($value)) {
        fail('Data pesanan tidak valid.', 400);
    }

    $value = trim($value);

    if (($required && $value === '') || strlen($value) > $max) {
        fail('Data pesanan tidak lengkap atau terlalu panjang.', 400);
    }

    return $value;
}


// =====================================
// ROLLBACK JIKA VALIDASI GAGAL
// =====================================

function orderAbort(PDO $pdo, string $message, int $status = 400): void
{
    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }

    fail($message, $status);
}


// =====================================
// DETAIL PESANAN PEMBELI
// =====================================

function getCustomerOrder(int $orderId, int $userId): array
{
    $order = query("
        SELECT
            id,
            code,
            user_id,
            customer_name,
            nim,
            pickup_time,
            payment_method,
            payment_status,
            note,
            total,
            status,
            created_at
        FROM orders
        WHERE id = ?
        AND user_id = ?
        AND checkout_key IS NOT NULL
    ", [$orderId, $userId])->fetch();

    if (!$order) {
        fail('Pesanan tidak ditemukan.', 404);
    }

    $order['id'] = (int) $order['id'];
    $order['total'] = (float) $order['total'];

    $payment = query("
        SELECT
            payment_code,
            payment_method,
            payment_channel,
            amount,
            status,
            paid_at,
            expired_at,
            snap_redirect_url
        FROM payments
        WHERE order_id = ?
    ", [$orderId])->fetch();

    $order['payment'] = $payment ?: null;

    $stands = query("
        SELECT
            so.id,
            so.stand_id,
            so.subtotal,
            so.status,
            s.name AS stand_name,
            s.stand_number
        FROM stand_orders so
        INNER JOIN stands s ON s.id = so.stand_id
        WHERE so.order_id = ?
        ORDER BY s.stand_number ASC
    ", [$orderId])->fetchAll();

    foreach ($stands as &$stand) {

        $stand['id'] = (int) $stand['id'];
        $stand['stand_id'] = (int) $stand['stand_id'];
        $stand['subtotal'] = (float) $stand['subtotal'];

        $items = query("
            SELECT
                id,
                menu_item_id,
                product_name,
                price,
                qty,
                option_label
            FROM order_items
            WHERE stand_order_id = ?
            ORDER BY id ASC
        ", [$stand['id']])->fetchAll();

        foreach ($items as &$item) {
            $item['price'] = (float) $item['price'];
            $item['qty'] = (int) $item['qty'];
        }

        unset($item);

        $stand['items'] = $items;
    }

    unset($stand);

    $order['stands'] = $stands;

    return $order;
}


// =====================================
// HANDLE API ORDERS
// =====================================

function handleOrders(
    PDO $pdo,
    string $action,
    array $input,
    array $user
): void {

    $actions = [
        'checkout_order',
        'customer_get_orders',
        'customer_get_order_detail',
        'customer_cancel_order'
    ];

    if (!in_array($action, $actions, true)) {
        return;
    }

    if ($user['role'] !== 'mahasiswa') {
        fail('Akses khusus pembeli.', 403);
    }

    $userId = (int) $user['id'];


    // =====================================
    // CHECKOUT MULTI-STAND
    // =====================================

    if ($action === 'checkout_order') {

        $order = $input['order'] ?? [];
        $items = $input['items'] ?? [];

        if (
            !is_array($order) ||
            !is_array($items) ||
            count($items) < 1 ||
            count($items) > 50
        ) {
            fail('Keranjang tidak valid.', 400);
        }

        $customerName = orderText(
            $order['customer_name'] ?? '', 100
        );

        $nim = orderText(
            $order['nim'] ?? '', 30
        );

        $pickupTime = orderText(
            $order['pickup_time'] ?? '', 20
        );

        $note = orderText(
            $order['note'] ?? '', 1000, false
        );

        $method = $order['payment_method'] ?? '';

        if (!in_array($method, ['cash', 'midtrans'], true)) {
            fail('Metode pembayaran tidak valid.', 400);
        }

        // Midtrans akan diaktifkan setelah integrasi Snap.
        if ($method === 'midtrans') {
            midtransConfig();
        }

        $checkoutKey = $input['checkout_key'] ?? '';

        if (
            !is_string($checkoutKey) ||
            !preg_match('/^[a-zA-Z0-9_-]{16,64}$/D', $checkoutKey)
        ) {
            fail('Checkout key tidak valid.', 400);
        }

        $normalizedItems = [];
        $requiredStock = [];

        foreach ($items as $item) {

            if (!is_array($item)) {
                fail('Item pesanan tidak valid.', 400);
            }

            $productId = filter_var(
                $item['product_id'] ?? null,
                FILTER_VALIDATE_INT
            );

            $qty = filter_var(
                $item['qty'] ?? null,
                FILTER_VALIDATE_INT
            );

            if (
                !$productId ||
                $productId < 1 ||
                $qty === false ||
                $qty < 1 ||
                $qty > 100
            ) {
                fail('Produk atau jumlah tidak valid.', 400);
            }

            $option = orderText(
                $item['option_label'] ?? '', 50, false
            );

            $normalizedItems[] = [
                'product_id' => $productId,
                'qty' => $qty,
                'option_label' => $option
            ];

            $requiredStock[$productId] =
                ($requiredStock[$productId] ?? 0) + $qty;

            if ($requiredStock[$productId] > 100) {
                fail('Maksimal 100 item untuk setiap produk.', 400);
            }
        }

        $checkoutHash = hash('sha256', json_encode([
            $customerName,
            $nim,
            $pickupTime,
            $note,
            $method,
            $normalizedItems
        ], JSON_THROW_ON_ERROR));

        // Urutan penguncian produk dibuat konsisten.
        ksort($requiredStock);

        $pdo->beginTransaction();

        // Mencegah checkout bersamaan dari akun yang sama.
        query(
            "SELECT id FROM users WHERE id = ? FOR UPDATE",
            [$userId]
        )->fetch();

        // Cegah pesanan ganda ketika request dikirim ulang.
        $existing = query("
            SELECT id, checkout_hash
            FROM orders
            WHERE user_id = ?
            AND checkout_key = ?
        ", [$userId, $checkoutKey])->fetch();

        if ($existing) {

            if ($existing['checkout_hash'] !== $checkoutHash) {
                orderAbort(
                    $pdo,
                    'Checkout key sudah digunakan untuk pesanan lain.',
                    409
                );
            }

            $pdo->commit();

            response(
                getCustomerOrder((int) $existing['id'], $userId)
            );
        }

        $products = [];

        foreach ($requiredStock as $productId => $qty) {

            $product = query("
                SELECT
                    m.*,
                    s.is_open AS stand_open,
                    s.is_active AS stand_active
                FROM menu_items m
                INNER JOIN stands s ON s.id = m.stand_id
                WHERE m.id = ?
                FOR UPDATE
            ", [$productId])->fetch();

            if (!$product) {
                orderAbort($pdo, 'Produk tidak ditemukan.', 404);
            }

            if (
                !(int) $product['is_active'] ||
                !(int) $product['is_available'] ||
                !(int) $product['stand_open'] ||
                !(int) $product['stand_active']
            ) {
                orderAbort(
                    $pdo,
                    $product['name'] . ' sedang tidak tersedia.',
                    409
                );
            }

            if (
                $product['stock'] !== null &&
                (int) $product['stock'] < $qty
            ) {
                orderAbort(
                    $pdo,
                    'Stok ' . $product['name'] . ' tidak mencukupi.',
                    409
                );
            }

            // KantinUntag menggunakan nominal rupiah bulat.
            $price = (string) $product['price'];

            if (
                !preg_match('/^\d{1,10}(\.0{1,2})?$/D', $price) ||
                (int) $price <= 0
            ) {
                orderAbort($pdo, 'Harga produk tidak valid.');
            }

            $product['price'] = (int) $price;
            $products[$productId] = $product;
        }

        // Kelompokkan item berdasarkan stand.

        $groups = [];
        $total = 0;

        foreach ($normalizedItems as $item) {

            $product = $products[$item['product_id']];
            $standId = (int) $product['stand_id'];

            $subtotal = $product['price'] * $item['qty'];

            if (!isset($groups[$standId])) {
                $groups[$standId] = [
                    'subtotal' => 0,
                    'items' => []
                ];
            }

            $groups[$standId]['subtotal'] += $subtotal;

            $groups[$standId]['items'][] = [
                'menu_item_id' => (int) $product['id'],
                'product_name' => $product['name'],
                'price' => $product['price'],
                'cost_price' => $product['cost_price'],
                'qty' => $item['qty'],
                'reserved_qty' => $product['stock'] === null
                    ? 0
                    : $item['qty'],
                'option_label' => $item['option_label']
            ];

            $total += $subtotal;
        }

        if ($total < 1 || $total > 9999999999) {
            orderAbort($pdo, 'Total pesanan tidak valid.');
        }

        // Buat pesanan utama.

        query("
            INSERT INTO orders (
                user_id,
                customer_name,
                nim,
                pickup_time,
                payment_method,
                payment_status,
                note,
                total,
                status,
                created_at,
                checkout_key,
                checkout_hash
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ", [
            $userId,
            $customerName,
            $nim,
            $pickupTime,
            $method === 'cash'
                ? 'Tunai saat Pengambilan'
                : 'Pembayaran Online',

            'Belum Dibayar',
            $note,
            $total,
            'Menunggu pembayaran',
            date('Y-m-d\TH:i:s'),
            $checkoutKey,
            $checkoutHash
        ]);

        $orderId = (int) $pdo->lastInsertId();

        $orderCode = 'KNT-' . str_pad(
            $orderId, 4, '0', STR_PAD_LEFT
        );

        query("
            UPDATE orders SET code = ? WHERE id = ?
        ", [$orderCode, $orderId]);

        // Buat pesanan masing-masing stand.

        foreach ($groups as $standId => $group) {

            query("
                INSERT INTO stand_orders (
                    order_id,
                    stand_id,
                    subtotal,
                    status
                ) VALUES (?, ?, ?, 'waiting_payment')
            ", [
                $orderId,
                $standId,
                $group['subtotal']
            ]);

            $standOrderId = (int) $pdo->lastInsertId();

            foreach ($group['items'] as $item) {

                query("
                    INSERT INTO order_items (
                        order_id,
                        stand_order_id,
                        menu_item_id,
                        product_name,
                        price,
                        cost_price,
                        qty,
                        reserved_qty,
                        option_label
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                ", [
                    $orderId,
                    $standOrderId,
                    $item['menu_item_id'],
                    $item['product_name'],
                    $item['price'],
                    $item['cost_price'],
                    $item['qty'],
                    $item['reserved_qty'],
                    $item['option_label']
                ]);
            }
        }

        // Reservasi stok selama menunggu pembayaran.

        foreach ($requiredStock as $productId => $qty) {

            if ($products[$productId]['stock'] !== null) {

                query("
                    UPDATE menu_items
                    SET stock = stock - ?
                    WHERE id = ?
                    AND stock >= ?
                ", [$qty, $productId, $qty]);
            }
        }

        // Buat tagihan pembayaran.

        query("
            INSERT INTO payments (
                order_id,
                payment_code,
                payment_method,
                payment_channel,
                provider,
                amount,
                status
            ) VALUES (?, ?, ?, ?, ?, ?, 'pending')
        ", [
            $orderId,
            $method === 'midtrans'
                ? 'KNT-' . bin2hex(random_bytes(16))
                : 'PAY-' . $orderCode,

            $method,
            $method === 'cash' ? 'cash' : null,
            $method === 'midtrans' ? 'midtrans' : null,
            $total
        ]);

        $pdo->commit();

        response(
            getCustomerOrder($orderId, $userId)
        );
    }


    // =====================================
    // GET CUSTOMER ORDERS
    // =====================================

    if ($action === 'customer_get_orders') {

        $orders = query("
            SELECT
                o.id,
                o.code,
                o.total,
                o.status,
                o.created_at,
                p.payment_method,
                p.status AS payment_status
            FROM orders o
            INNER JOIN payments p ON p.order_id = o.id
            WHERE o.user_id = ?
            AND o.checkout_key IS NOT NULL
            ORDER BY o.id DESC
        ", [$userId])->fetchAll();

        foreach ($orders as &$order) {
            $order['id'] = (int) $order['id'];
            $order['total'] = (float) $order['total'];
        }

        unset($order);

        response($orders);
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
    // GET ORDER DETAIL
    // =====================================

    if ($action === 'customer_get_order_detail') {

        response(
            getCustomerOrder($orderId, $userId)
        );
    }


    // =====================================
    // CANCEL UNPAID CASH ORDER
    // =====================================

    if ($action === 'customer_cancel_order') {

        $pdo->beginTransaction();

        $order = query("
            SELECT id
            FROM orders
            WHERE id = ?
            AND user_id = ?
            AND checkout_key IS NOT NULL
            FOR UPDATE
        ", [$orderId, $userId])->fetch();

        if (!$order) {
            orderAbort($pdo, 'Pesanan tidak ditemukan.', 404);
        }

        $payment = query("
            SELECT *
            FROM payments
            WHERE order_id = ?
            FOR UPDATE
        ", [$orderId])->fetch();

        if (
            !$payment ||
            $payment['payment_method'] !== 'cash' ||
            $payment['status'] !== 'pending'
        ) {
            orderAbort(
                $pdo,
                'Pesanan tidak dapat dibatalkan.',
                409
            );
        }

        // Kembalikan stok yang sebelumnya direservasi.

        $items = query("
            SELECT
                menu_item_id,
                SUM(reserved_qty) AS total_qty
            FROM order_items
            WHERE order_id = ?
            GROUP BY menu_item_id
            ORDER BY menu_item_id ASC
        ", [$orderId])->fetchAll();

        foreach ($items as $item) {

            query("
                UPDATE menu_items
                SET stock = stock + ?
                WHERE id = ?
                AND stock IS NOT NULL
            ", [
                $item['total_qty'],
                $item['menu_item_id']
            ]);
        }

        query("
            UPDATE payments
            SET status = 'cancelled'
            WHERE order_id = ?
        ", [$orderId]);

        query("
            UPDATE stand_orders
            SET status = 'cancelled'
            WHERE order_id = ?
        ", [$orderId]);

        query("
            UPDATE orders
            SET status = 'Dibatalkan',
                payment_status = 'Dibatalkan'
            WHERE id = ?
        ", [$orderId]);

        $pdo->commit();

        response(
            getCustomerOrder($orderId, $userId)
        );
    }
}
