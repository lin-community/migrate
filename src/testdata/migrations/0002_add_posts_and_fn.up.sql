CREATE TABLE posts (
    id BIGINT PRIMARY KEY,
    user_id BIGINT NOT NULL,
    title VARCHAR(200) NOT NULL,
    body TEXT NOT NULL DEFAULT ''
);

-- +migrate StatementBegin
CREATE OR REPLACE FUNCTION touch_post_body() RETURNS TRIGGER AS $fn$
BEGIN
    IF NEW.body IS NULL THEN
        NEW.body := 'empty; default';
    END IF;
    RETURN NEW;
END;
$fn$ LANGUAGE plpgsql;
-- +migrate StatementEnd
