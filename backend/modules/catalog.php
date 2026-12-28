
<?php

function handleCatalog(PDO $pdo, string $action, array $input): void
{
    switch ($action) {

        // =====================================
        // GET ALL STANDS
        // =====================================

        case 'get_stands':

            $stmt = $pdo->query("
                SELECT
                    s.*,
                    (
                        SELECT COUNT(*)
                        FROM menu_items m
                        WHERE m.stand_id = s.id
                        AND m.is_active = 1
                    ) AS total_products
                FROM stands s
                WHERE s.is_active = 1
                ORDER BY s.stand_number ASC
            ");

            response($stmt->fetchAll(PDO::FETCH_ASSOC));
            return;


        // =====================================
        // GET PRODUCTS BY STAND
        // =====================================

        case 'get_stand_menu':

            $standId = filter_var(
                $input['stand_id'] ?? null,
                FILTER_VALIDATE_INT
            );

            if (!$standId || $standId < 1) {
                fail('Stand tidak valid.', 400);
            }

            $stmt = $pdo->prepare("
                SELECT *
                FROM stands
                WHERE id = ?
                AND is_active = 1
            ");

            $stmt->execute([$standId]);

            $stand = $stmt->fetch(PDO::FETCH_ASSOC);

            if (!$stand) {
                fail('Stand tidak ditemukan.', 404);
            }

            $stmt = $pdo->prepare("
                SELECT
                    m.id,
                    m.stand_id,
                    m.name,
                    m.price,
                    m.category,
                    m.description,
                    m.art,
                    m.type,
                    m.image_url,
                    m.stock,
                    m.is_available,
                    s.name AS stand_name,
                    s.stand_number,
                    s.is_open
                FROM menu_items m
                INNER JOIN stands s
                    ON s.id = m.stand_id
                WHERE m.stand_id = ?
                AND m.is_active = 1
                ORDER BY m.name ASC
            ");

            $stmt->execute([$standId]);

            response([
                'stand' => $stand,
                'products' => $stmt->fetchAll(PDO::FETCH_ASSOC)
            ]);

            return;


        // =====================================
        // GET POPULAR MENU
        // =====================================

        case 'get_popular_menu':

            $stmt = $pdo->query("
                SELECT
                    m.id,
                    m.stand_id,
                    m.name,
                    m.price,
                    m.category,
                    m.description,
                    m.art,
                    m.type,
                    m.image_url,
                    m.stock,
                    m.is_available,

                    s.name AS stand_name,
                    s.stand_number,
                    s.is_open,

                    COALESCE(sales.total_sold, 0)
                        AS total_sold

                FROM menu_items m

                INNER JOIN stands s
                    ON s.id = m.stand_id

                LEFT JOIN (
                    SELECT
                        oi.menu_item_id,
                        SUM(oi.qty) AS total_sold

                    FROM order_items oi

                    INNER JOIN stand_orders so
                        ON so.id = oi.stand_order_id

                    INNER JOIN payments p
                        ON p.order_id = so.order_id

                    WHERE so.status = 'completed'
                    AND p.status = 'paid'

                    GROUP BY oi.menu_item_id

                ) sales ON sales.menu_item_id = m.id

                WHERE m.is_active = 1
                AND m.is_available = 1
                AND s.is_active = 1
                AND s.is_open = 1
                AND (m.stock IS NULL OR m.stock > 0)

                ORDER BY total_sold DESC, m.id ASC

                LIMIT 20
            ");

            response($stmt->fetchAll(PDO::FETCH_ASSOC));
            return;
    }
}
