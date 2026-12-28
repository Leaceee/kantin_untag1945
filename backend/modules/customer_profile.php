
<?php

function handleCustomerProfile(
    PDO $pdo,
    string $action,
    array $input,
    array $user
): void {

    if ($action !== 'customer_get_profile') {
        return;
    }

    // Hanya mahasiswa yang dapat mengakses.

    if ($user['role'] !== 'mahasiswa') {
        fail('Akses khusus mahasiswa.', 403);
    }

    $userId = (int) $user['id'];

    // =====================================
    // INFORMASI AKUN
    // =====================================

    $profile = query("
        SELECT
            id,
            name,
            username,
            email,
            google_id,
            role,
            created_at
        FROM users
        WHERE id = ?
        AND role = 'mahasiswa'
        LIMIT 1
    ", [$userId])->fetch();

    if (!$profile) {
        fail('Profil mahasiswa tidak ditemukan.', 404);
    }

    $profile['id'] = (int) $profile['id'];

    $profile['google_linked'] =
        !empty($profile['google_id']);

    // =====================================
    // RINGKASAN PESANAN
    // =====================================

    $summary = query("
        SELECT
            COUNT(*) AS total_orders,

            COALESCE(SUM(
                CASE
                    WHEN p.status = 'pending'
                    AND LOWER(o.status) <> 'dibatalkan'
                    THEN 1

                    WHEN p.status = 'paid'
                    AND LOWER(o.status) NOT IN (
                        'selesai',
                        'completed',
                        'dibatalkan',
                        'cancelled'
                    )
                    THEN 1

                    ELSE 0
                END
            ), 0) AS active_orders,

            COALESCE(SUM(
                CASE
                    WHEN p.status = 'paid'
                    AND LOWER(o.status) IN (
                        'selesai',
                        'completed'
                    )
                    THEN 1
                    ELSE 0
                END
            ), 0) AS completed_orders,

            COALESCE(SUM(
                CASE
                    WHEN p.status IN (
                        'expired',
                        'cancelled',
                        'failed'
                    )
                    THEN 1
                    ELSE 0
                END
            ), 0) AS cancelled_orders,

            COALESCE(SUM(
                CASE
                    WHEN p.status = 'paid'
                    THEN p.amount
                    ELSE 0
                END
            ), 0) AS total_spending

        FROM orders o

        INNER JOIN payments p
            ON p.order_id = o.id

        WHERE o.user_id = ?
        AND o.checkout_key IS NOT NULL

    ", [$userId])->fetch();

    // =====================================
    // FORMAT DATA
    // =====================================

    $summary['total_orders'] =
        (int) $summary['total_orders'];

    $summary['active_orders'] =
        (int) $summary['active_orders'];

    $summary['completed_orders'] =
        (int) $summary['completed_orders'];

    $summary['cancelled_orders'] =
        (int) $summary['cancelled_orders'];

    $summary['total_spending'] =
        (float) $summary['total_spending'];

    // =====================================
    // RESPONSE
    // =====================================

    response([
        'profile' => $profile,
        'summary' => $summary
    ]);
}
