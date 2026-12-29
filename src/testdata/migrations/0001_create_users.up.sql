-- Initial users table; comments with semicolons; must not split!
CREATE TABLE users (
    id BIGINT PRIMARY KEY,
    username VARCHAR(64) NOT NULL,
    email VARCHAR(255) NOT NULL,
    note TEXT DEFAULT 'hello; world; ''quoted'''
);

/* Block comment with ; semicolon ; inside */
INSERT INTO users (id, username, email) VALUES (1, 'admin', 'admin@example.com');
