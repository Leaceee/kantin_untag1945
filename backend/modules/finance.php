
<?php

// =====================================
// FILTER PERIODE LAPORAN
// =====================================

function financePeriod(array $input): array
{
    $period = $input['period'] ?? 'today';

    // Gunakan tanggal database agar konsisten dengan paid_at.
    $row = query("SELECT CURDATE() AS today")->fetch();

    $today = new DateTimeImmutable($row['today']);

    switch ($period) {

        case 'today':
            $start = $today;
            $end = $today->modify('+1 day');
            break;

        case 'week':
            $start = $today->modify('monday this week');
            $end = $start->modify('+7 days');
            break;

        case 'month':
            $start = $today->modify('first day of this month');
            $end = $start->modify('+1 month');
            break;

        default:
            fail('Periode laporan tidak valid.', 400);
    }

    return [
        'period' => $period,
        'start' => $start->format('Y-m-d'),
        'end' => $end->format('Y-m-d')
    ];
}


// =====================================
// FILTER TRANSAKSI KEUANGAN
// =====================================

function financeFilter(
    array $range,
    ?int $standId
): array {

    $where = "
        WHERE p.status = 'paid'
        AND p.paid_at >= ?
        AND p.paid_at < ?
        AND so.status IN (
            'pending',
            'processing',
            'ready',
            'completed'
        )
    ";

    $params = [
        $range['start'],
        $range['end']
    ];

    if ($standId !== null) {
        $where .= " AND so.stand_id = ?";
        $params[] = $standId;
    }

    return [$where, $params];
}


// =====================================
// RINGKASAN KEUANGAN
// =====================================

function financeSummary(
    array $range,
    ?int $standId = null
): array {

    [$where, $params] = financeFilter(
        $range,
        $standId
    );

    $summary = query("
        SELECT
            COUNT(*) AS total_orders,

            COALESCE(SUM(so.subtotal), 0)
                AS gross_sales,

            COALESCE(SUM(
                CASE WHEN p.payment_method = 'cash'
                THEN so.subtotal ELSE 0 END
            ), 0) AS cash_sales,

            COALESCE(SUM(
                CASE WHEN p.payment_method = 'midtrans'
                THEN so.subtotal ELSE 0 END
            ), 0) AS online_sales,

            COALESCE(SUM(items.total_items), 0)
                AS total_items,

            COALESCE(SUM(items.total_cost), 0)
                AS recorded_cost,

            COALESCE(SUM(
                CASE
                    WHEN items.total_items IS NULL
                    OR items.missing_cost > 0
                    THEN 1 ELSE 0
                END
            ), 0) AS orders_missing_cost,

            COALESCE(SUM(
                CASE WHEN so.status = 'completed'
                THEN 1 ELSE 0 END
            ), 0) AS completed_orders,

            COALESCE(SUM(
                CASE WHEN st.status = 'paid'
                THEN si.amount ELSE 0 END
            ), 0) AS received_amount,

            COALESCE(SUM(
                CASE WHEN st.status = 'pending'
                THEN si.amount ELSE 0 END
            ), 0) AS pending_settlement,

            COALESCE(SUM(
                CASE
                    WHEN so.status = 'completed'
                    AND si.id IS NULL
                    THEN so.subtotal ELSE 0
                END
            ), 0) AS available_settlement

        FROM stand_orders so

        INNER JOIN payments p
            ON p.order_id = so.order_id

        LEFT JOIN (
            SELECT
                stand_order_id,
                SUM(qty) AS total_items,
                SUM(cost_price * qty) AS total_cost,
                SUM(cost_price IS NULL) AS missing_cost
            FROM order_items
            GROUP BY stand_order_id
        ) items ON items.stand_order_id = so.id

        LEFT JOIN settlement_items si
            ON si.stand_order_id = so.id

        LEFT JOIN settlements st
            ON st.id = si.settlement_id

        $where

    ", $params)->fetch();

    $integerFields = [
        'total_orders',
        'total_items',
        'orders_missing_cost',
        'completed_orders'
    ];

    foreach ($summary as $key => $value) {

        $summary[$key] = in_array(
            $key, $integerFields, true
        ) ? (int) $value : (float) $value;
    }

    // Laba hanya dihitung jika semua harga modal tercatat.

    $summary['gross_profit'] =
        $summary['orders_missing_cost'] === 0
        ? $summary['gross_sales']
            - $summary['recorded_cost']
        : null;

    $summary['outstanding_amount'] =
        $summary['gross_sales']
        - $summary['received_amount'];

    $summary['unfinished_orders'] =
        $summary['total_orders']
        - $summary['completed_orders'];

    return $summary;
}


// =====================================
// LAPORAN KEUANGAN LENGKAP
// =====================================

function financeReport(
    array $range,
    ?int $standId = null
): array {

    [$where, $params] = financeFilter(
        $range,
        $standId
    );

    // Ringkasan berdasarkan metode pembayaran.

    $channels = query("
        SELECT
            COALESCE(
                p.payment_channel,
                p.payment_method
            ) AS channel,

            COUNT(*) AS total_orders,
            SUM(so.subtotal) AS total_sales

        FROM stand_orders so

        INNER JOIN payments p
            ON p.order_id = so.order_id

        $where

        GROUP BY
            COALESCE(
                p.payment_channel,
                p.payment_method
            )

        ORDER BY total_sales DESC

    ", $params)->fetchAll();

    foreach ($channels as &$channel) {
        $channel['total_orders'] =
            (int) $channel['total_orders'];

        $channel['total_sales'] =
            (float) $channel['total_sales'];
    }

    unset($channel);

    // Grafik omzet per tanggal.

    $daily = query("
        SELECT
            DATE(p.paid_at) AS date,
            COUNT(*) AS total_orders,
            SUM(so.subtotal) AS total_sales

        FROM stand_orders so

        INNER JOIN payments p
            ON p.order_id = so.order_id

        $where

        GROUP BY DATE(p.paid_at)
        ORDER BY DATE(p.paid_at) ASC

    ", $params)->fetchAll();

    foreach ($daily as &$day) {
        $day['total_orders'] =
            (int) $day['total_orders'];

        $day['total_sales'] =
            (float) $day['total_sales'];
    }

    unset($day);

    // Produk terlaris berdasarkan item yang sudah dibayar.

    $products = query("
        SELECT
            so.stand_id,
            oi.menu_item_id,
            oi.product_name,
            SUM(oi.qty) AS total_sold,
            SUM(oi.price * oi.qty) AS total_sales

        FROM order_items oi

        INNER JOIN stand_orders so
            ON so.id = oi.stand_order_id

        INNER JOIN payments p
            ON p.order_id = so.order_id

        $where

        GROUP BY
            so.stand_id,
            oi.menu_item_id,
            oi.product_name

        ORDER BY total_sold DESC
        LIMIT 10

    ", $params)->fetchAll();

    foreach ($products as &$product) {

        $product['stand_id'] =
            (int) $product['stand_id'];

        $product['menu_item_id'] =
            (int) $product['menu_item_id'];

        $product['total_sold'] =
            (int) $product['total_sold'];

        $product['total_sales'] =
            (float) $product['total_sales'];
    }

    unset($product);

    return [
        'period' => $range['period'],
        'start_date' => $range['start'],
        'end_date' => (
            new DateTimeImmutable($range['end'])
        )->modify('-1 day')->format('Y-m-d'),

        'summary' => financeSummary($range, $standId),
        'payment_channels' => $channels,
        'daily_sales' => $daily,
        'top_products' => $products
    ];
}


// =====================================
// RIWAYAT PENCAIRAN DANA
// =====================================

function getSettlementHistory(
    ?int $standId = null
): array {

    $sql = "
        SELECT
            st.*,
            s.name AS stand_name,
            s.stand_number,

            (
                SELECT COUNT(*)
                FROM settlement_items si
                WHERE si.settlement_id = st.id
            ) AS total_orders

        FROM settlements st

        INNER JOIN stands s
            ON s.id = st.stand_id
    ";

    $params = [];

    if ($standId !== null) {
        $sql .= " WHERE st.stand_id = ?";
        $params[] = $standId;
    }

    $sql .= " ORDER BY st.id DESC LIMIT 100";

    $data = query($sql, $params)->fetchAll();

    foreach ($data as &$item) {

        $item['id'] = (int) $item['id'];
        $item['stand_id'] = (int) $item['stand_id'];
        $item['total_orders'] = (int) $item['total_orders'];

        foreach ([
            'total_sales',
            'admin_fee',
            'net_amount'
        ] as $field) {
            $item[$field] = (float) $item[$field];
        }
    }

    unset($item);

    return $data;
}


// =====================================
// HANDLE API FINANCE
// =====================================

function handleFinance(
    PDO $pdo,
    string $action,
    array $input,
    array $user
): void {

    $actions = [
        'stand_get_finance',
        'stand_get_settlements',
        'admin_get_finance',
        'admin_get_stand_finance',
        'admin_get_settlements',
        'admin_create_settlement',
        'admin_confirm_settlement'
    ];

    if (!in_array($action, $actions, true)) {
        return;
    }


    // =====================================
    // STAND - DASHBOARD KEUANGAN
    // =====================================

    if ($action === 'stand_get_finance') {

        $stand = getOwnedStand($pdo, $user);

        $range = financePeriod($input);

        response([
            'stand' => $stand,
            ...financeReport(
                $range,
                (int) $stand['id']
            )
        ]);
    }


    // =====================================
    // STAND - RIWAYAT PENCAIRAN
    // =====================================

    if ($action === 'stand_get_settlements') {

        $stand = getOwnedStand($pdo, $user);

        response(
            getSettlementHistory((int) $stand['id'])
        );
    }


    // Semua endpoint berikut khusus admin.

    adminOnly($user);


    // =====================================
    // ADMIN - LAPORAN SEMUA STAND
    // =====================================

    if ($action === 'admin_get_finance') {

        $range = financePeriod($input);

        $report = financeReport($range);

        $stands = query("
            SELECT id, name, stand_number, is_active
            FROM stands
            ORDER BY stand_number ASC
        ")->fetchAll();

        foreach ($stands as &$stand) {

            $stand['id'] = (int) $stand['id'];

            $stand['finance'] = financeSummary(
                $range,
                $stand['id']
            );
        }

        unset($stand);

        $report['stands'] = $stands;

        response($report);
    }


    // =====================================
    // ADMIN - LAPORAN STAND TERTENTU
    // =====================================

    if ($action === 'admin_get_stand_finance') {

        $standId = filter_var(
            $input['stand_id'] ?? null,
            FILTER_VALIDATE_INT
        );

        if (!$standId || $standId < 1) {
            fail('ID stand tidak valid.', 400);
        }

        $stand = query("
            SELECT *
            FROM stands
            WHERE id = ?
        ", [$standId])->fetch();

        if (!$stand) {
            fail('Stand tidak ditemukan.', 404);
        }

        response([
            'stand' => $stand,
            ...financeReport(
                financePeriod($input),
                $standId
            )
        ]);
    }


    // =====================================
    // ADMIN - RIWAYAT PENCAIRAN
    // =====================================

    if ($action === 'admin_get_settlements') {

        response(getSettlementHistory());
    }


    // =====================================
    // ADMIN - BUAT PENCAIRAN
    // =====================================

    if ($action === 'admin_create_settlement') {

        $standId = filter_var(
            $input['stand_id'] ?? null,
            FILTER_VALIDATE_INT
        );

        if (!$standId || $standId < 1) {
            fail('ID stand tidak valid.', 400);
        }

        $range = financePeriod($input);

        $pdo->beginTransaction();

        // Cegah dua pencairan bersamaan untuk satu stand.

        $stand = query("
            SELECT id
            FROM stands
            WHERE id = ?
            FOR UPDATE
        ", [$standId])->fetch();

        if (!$stand) {
            orderAbort(
                $pdo,
                'Stand tidak ditemukan.',
                404
            );
        }

        // Hanya pesanan lunas, selesai,
        // dan belum dialokasikan ke pencairan.

        $orders = query("
            SELECT
                so.id,
                so.subtotal

            FROM stand_orders so

            INNER JOIN payments p
                ON p.order_id = so.order_id

            WHERE so.stand_id = ?
            AND so.status = 'completed'
            AND p.status = 'paid'
            AND p.paid_at >= ?
            AND p.paid_at < ?

            AND NOT EXISTS (
                SELECT 1
                FROM settlement_items si
                WHERE si.stand_order_id = so.id
            )

            ORDER BY so.id ASC
            FOR UPDATE

        ", [
            $standId,
            $range['start'],
            $range['end']
        ])->fetchAll();

        if (!$orders) {
            orderAbort(
                $pdo,
                'Tidak ada dana yang siap dicairkan.',
                400
            );
        }

        // Versi awal: nominal rupiah bulat, tanpa admin fee.

        $total = 0;

        foreach ($orders as $order) {

            $amount = (string) $order['subtotal'];

            if (
                !preg_match(
                    '/^\d{1,10}(\.0{1,2})?$/D',
                    $amount
                )
            ) {
                orderAbort(
                    $pdo,
                    'Nominal pencairan tidak valid.'
                );
            }

            $total += (int) $amount;
        }

        if ($total < 1 || $total > 9999999999) {

            orderAbort(
                $pdo,
                'Total pencairan di luar batas.'
            );
        }

        $code = 'SET-' . bin2hex(random_bytes(12));

        $periodEnd = (
            new DateTimeImmutable($range['end'])
        )->modify('-1 day')->format('Y-m-d');

        query("
            INSERT INTO settlements (
                stand_id,
                settlement_code,
                period_start,
                period_end,
                total_sales,
                admin_fee,
                net_amount,
                status
            ) VALUES (?, ?, ?, ?, ?, 0, ?, 'pending')

        ", [
            $standId,
            $code,
            $range['start'],
            $periodEnd,
            $total,
            $total
        ]);

        $settlementId = (int) $pdo->lastInsertId();

        foreach ($orders as $order) {

            query("
                INSERT INTO settlement_items (
                    settlement_id,
                    stand_order_id,
                    amount
                ) VALUES (?, ?, ?)

            ", [
                $settlementId,
                $order['id'],
                $order['subtotal']
            ]);
        }

        $pdo->commit();

        response([
            'id' => $settlementId,
            'settlement_code' => $code,
            'stand_id' => $standId,
            'net_amount' => $total,
            'total_orders' => count($orders),
            'status' => 'pending'
        ]);
    }


    // =====================================
    // ADMIN - KONFIRMASI PENCAIRAN
    // =====================================

    if ($action === 'admin_confirm_settlement') {

        $settlementId = filter_var(
            $input['settlement_id'] ?? null,
            FILTER_VALIDATE_INT
        );

        $method = $input['payment_method'] ?? '';

        if (
            !$settlementId ||
            $settlementId < 1 ||
            !in_array(
                $method,
                ['cash', 'bank_transfer'],
                true
            )
        ) {
            fail('Data pencairan tidak valid.', 400);
        }

        $note = orderText(
            $input['note'] ?? '',
            1000,
            false
        );

        $pdo->beginTransaction();

        $settlement = query("
            SELECT *
            FROM settlements
            WHERE id = ?
            FOR UPDATE

        ", [$settlementId])->fetch();

        if (!$settlement) {
            orderAbort(
                $pdo,
                'Pencairan tidak ditemukan.',
                404
            );
        }

        // Konfirmasi yang sama tidak diproses dua kali.

        if ($settlement['status'] === 'paid') {

            $pdo->commit();

            response([
                'id' => $settlementId,
                'status' => 'paid',
                'message' => 'Dana sudah dikonfirmasi.'
            ]);
        }

        if ($settlement['status'] !== 'pending') {

            orderAbort(
                $pdo,
                'Pencairan tidak dapat dikonfirmasi.',
                409
            );
        }

        // Periksa kembali seluruh transaksi terkait.

        $items = query("
            SELECT
                si.amount,
                so.stand_id,
                so.subtotal,
                so.status AS order_status,
                p.status AS payment_status

            FROM settlement_items si

            INNER JOIN stand_orders so
                ON so.id = si.stand_order_id

            INNER JOIN payments p
                ON p.order_id = so.order_id

            WHERE si.settlement_id = ?
            FOR UPDATE

        ", [$settlementId])->fetchAll();

        if (!$items) {
            orderAbort($pdo, 'Rincian pencairan kosong.');
        }

        $total = 0;

        foreach ($items as $item) {

            if (
                (int) $item['stand_id']
                    !== (int) $settlement['stand_id'] ||

                $item['order_status'] !== 'completed' ||

                $item['payment_status'] !== 'paid' ||

                (int) $item['amount']
                    !== (int) $item['subtotal']
            ) {
                orderAbort(
                    $pdo,
                    'Ada transaksi yang perlu diperiksa.',
                    409
                );
            }

            $total += (int) $item['amount'];
        }

        if (
            $total !== (int) $settlement['net_amount'] ||
            $total !== (int) $settlement['total_sales'] ||
            (float) $settlement['admin_fee'] !== 0.0
        ) {
            orderAbort(
                $pdo,
                'Total pencairan tidak sesuai.',
                409
            );
        }

        query("
            UPDATE settlements
            SET
                status = 'paid',
                payment_method = ?,
                note = ?,
                paid_by = ?,
                paid_at = NOW()
            WHERE id = ?

        ", [
            $method,
            $note,
            $user['id'],
            $settlementId
        ]);

        $pdo->commit();

        response([
            'id' => $settlementId,
            'status' => 'paid',
            'net_amount' => $total,
            'message' => 'Penyerahan dana berhasil dicatat.'
        ]);
    }
}
