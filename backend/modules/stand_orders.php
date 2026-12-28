
<?php

// =====================================
// DETAIL PESANAN STAND
// =====================================

function getStandOrderDetail(
    int $standOrderId,
    int $standId
): array {

    $order = query("
        SELECT
            so.id,
            so.order_id,
            so.stand_id,
            so.subtotal,
            so.status,
            so.created_at,
            so.processed_at,
            so.ready_at,
            so.completed_at,

            o.code,
            o.customer_name,
            o.pickup_time,
            o.note,

            p.payment_method,
            p.payment_channel,
            p.status AS payment_status,
            p.paid_at

        FROM stand_orders so

        INNER JOIN orders o
            ON o.id = so.order_id

        INNER JOIN payments p
            ON p.order_id = o.id

        WHERE so.id = ?
        AND so.stand_id = ?
        AND p.status = 'paid'

    ", [$standOrderId, $standId])->fetch();

    if (!$order) {
        fail('Pesanan tidak ditemukan.', 404);
    }

    $order['id'] = (int) $order['id'];
    $order['order_id'] = (int) $order['order_id'];
    $order['stand_id'] = (int) $order['stand_id'];
    $order['subtotal'] = (float) $order['subtotal'];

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
    ", [$standOrderId])->fetchAll();

    foreach ($items as &$item) {

        $item['id'] = (int) $item['id'];
        $item['price'] = (float) $item['price'];
        $item['qty'] = (int) $item['qty'];
        $item['subtotal'] =
            $item['price'] * $item['qty'];
    }

    unset($item);

    $order['items'] = $items;

    return $order;
}


// =====================================
// SINKRONISASI STATUS PESANAN UTAMA
// =====================================

function syncMainOrderStatus(int $orderId): void
{
    $rows = query("
        SELECT status
        FROM stand_orders
        WHERE order_id = ?
        FOR UPDATE
    ", [$orderId])->fetchAll();

    if (!$rows) {
        return;
    }

    $statuses = array_column($rows, 'status');

    $total = count($statuses);

    $completed = count(array_filter(
        $statuses,
        fn($s) => $s === 'completed'
    ));

    $ready = count(array_filter(
        $statuses,
        fn($s) => $s === 'ready'
    ));

    $processing = count(array_filter(
        $statuses,
        fn($s) => $s === 'processing'
    ));

    if ($completed === $total) {

        $status = 'Selesai';

    } elseif (($ready + $completed) === $total) {

        $status = 'Siap diambil';

    } elseif (($processing + $ready + $completed) > 0) {

        $status = 'Sedang diproses';

    } else {

        $status = 'Menunggu diproses';
    }

    query("
        UPDATE orders
        SET status = ?
        WHERE id = ?
        AND payment_status = 'Sudah Dibayar'
    ", [$status, $orderId]);
}


// =====================================
// HANDLE API PESANAN STAND
// =====================================

function handleStandOrders(
    PDO $pdo,
    string $action,
    array $input,
    array $user
): void {

    $actions = [
        'stand_get_orders',
        'stand_get_order_detail',
        'stand_update_order_status',
        'stand_get_order_summary'
    ];

    if (!in_array($action, $actions, true)) {
        return;
    }

    // Stand ditentukan berdasarkan akun login.

    $stand = getOwnedStand($pdo, $user);

    $standId = (int) $stand['id'];


    // =====================================
    // GET ALL STAND ORDERS
    // =====================================

    if ($action === 'stand_get_orders') {

        $status = $input['status'] ?? 'all';

        $allowed = [
            'all',
            'pending',
            'processing',
            'ready',
            'completed'
        ];

        if (!in_array($status, $allowed, true)) {
            fail('Filter status tidak valid.', 400);
        }

        $sql = "
            SELECT
                so.id,
                so.order_id,
                so.stand_id,
                so.subtotal,
                so.status,
                so.created_at,

                o.code,
                o.customer_name,
                o.pickup_time,

                p.payment_method,
                p.payment_channel,
                p.status AS payment_status,
                p.paid_at,

                (
                    SELECT COALESCE(SUM(oi.qty), 0)
                    FROM order_items oi
                    WHERE oi.stand_order_id = so.id
                ) AS total_items

            FROM stand_orders so

            INNER JOIN orders o
                ON o.id = so.order_id

            INNER JOIN payments p
                ON p.order_id = o.id

            WHERE so.stand_id = ?
            AND p.status = 'paid'
            AND so.status IN (
                'pending',
                'processing',
                'ready',
                'completed'
            )
        ";

        $params = [$standId];

        if ($status !== 'all') {

            $sql .= " AND so.status = ?";

            $params[] = $status;
        }

        $sql .= "
            ORDER BY
                CASE so.status
                    WHEN 'pending' THEN 1
                    WHEN 'processing' THEN 2
                    WHEN 'ready' THEN 3
                    ELSE 4
                END,
                p.paid_at ASC,
                so.id ASC
        ";

        $orders = query(
            $sql,
            $params
        )->fetchAll();

        foreach ($orders as &$order) {

            $order['id'] = (int) $order['id'];
            $order['order_id'] = (int) $order['order_id'];
            $order['stand_id'] = (int) $order['stand_id'];
            $order['subtotal'] = (float) $order['subtotal'];
            $order['total_items'] = (int) $order['total_items'];
        }

        unset($order);

        response($orders);
    }


    // =====================================
    // ORDER SUMMARY
    // =====================================

    if ($action === 'stand_get_order_summary') {

        $summary = query("
            SELECT

                COUNT(*) AS total_orders,

                COALESCE(SUM(
                    so.status = 'pending'
                ), 0) AS pending,

                COALESCE(SUM(
                    so.status = 'processing'
                ), 0) AS processing,

                COALESCE(SUM(
                    so.status = 'ready'
                ), 0) AS ready,

                COALESCE(SUM(
                    so.status = 'completed'
                ), 0) AS completed

            FROM stand_orders so

            INNER JOIN payments p
                ON p.order_id = so.order_id

            WHERE so.stand_id = ?
            AND p.status = 'paid'
            AND so.status IN (
                'pending',
                'processing',
                'ready',
                'completed'
            )

        ", [$standId])->fetch();

        foreach ($summary as $key => $value) {
            $summary[$key] = (int) $value;
        }

        response($summary);
    }


    // =====================================
    // VALIDASI STAND ORDER ID
    // =====================================

    $standOrderId = filter_var(
        $input['stand_order_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    if (!$standOrderId || $standOrderId < 1) {

        fail('ID pesanan tidak valid.', 400);
    }


    // =====================================
    // GET ORDER DETAIL
    // =====================================

    if ($action === 'stand_get_order_detail') {

        response(
            getStandOrderDetail(
                $standOrderId,
                $standId
            )
        );
    }


    // =====================================
    // UPDATE ORDER STATUS
    // =====================================

    if ($action === 'stand_update_order_status') {

        $newStatus = $input['status'] ?? '';

        if (!in_array($newStatus, [
            'processing',
            'ready',
            'completed'
        ], true)) {

            fail('Status pesanan tidak valid.', 400);
        }

        $existing = getStandOrderDetail(
            $standOrderId,
            $standId
        );

        $pdo->beginTransaction();

        // Kunci pesanan utama dan pembayaran.

        [$mainOrder, $payment] = lockOrderPayment(
            $pdo,
            (int) $existing['order_id']
        );

        if ($payment['status'] !== 'paid') {

            orderAbort(
                $pdo,
                'Pesanan belum dibayar.',
                409
            );
        }

        $order = query("
            SELECT *
            FROM stand_orders
            WHERE id = ?
            AND stand_id = ?
            AND order_id = ?
            FOR UPDATE
        ", [
            $standOrderId,
            $standId,
            $mainOrder['id']
        ])->fetch();

        if (!$order) {

            orderAbort(
                $pdo,
                'Pesanan tidak ditemukan.',
                404
            );
        }

        // Request yang sama tidak diproses dua kali.

        if ($order['status'] === $newStatus) {

            $pdo->commit();

            response(
                getStandOrderDetail(
                    $standOrderId,
                    $standId
                )
            );
        }

        // Aturan perpindahan status.

        $transitions = [
            'pending' => 'processing',
            'processing' => 'ready',
            'ready' => 'completed'
        ];

        $expected = $transitions[
            $order['status']
        ] ?? null;

        if ($expected !== $newStatus) {

            orderAbort(
                $pdo,
                'Perubahan status tidak diizinkan.',
                409
            );
        }

        // Simpan waktu setiap tahapan.

        $timeColumns = [
            'processing' => 'processed_at',
            'ready' => 'ready_at',
            'completed' => 'completed_at'
        ];

        $timeColumn = $timeColumns[$newStatus];

        query("
            UPDATE stand_orders
            SET
                status = ?,
                `$timeColumn` = NOW()
            WHERE id = ?
            AND stand_id = ?
        ", [
            $newStatus,
            $standOrderId,
            $standId
        ]);

        // Update status pesanan utama pembeli.

        syncMainOrderStatus(
            (int) $order['order_id']
        );

        $pdo->commit();

        response(
            getStandOrderDetail(
                $standOrderId,
                $standId
            )
        );
    }
}
