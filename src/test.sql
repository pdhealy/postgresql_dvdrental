SELECT version();

SELECT current_database();

SELECT current_user;

SELECT
    tablename,
    tableowner
FROM pg_tables
WHERE schemaname = 'public';

-- SELECT * from actor;

SELECT first_name FROM customer;
