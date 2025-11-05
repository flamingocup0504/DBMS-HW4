-- CONSTRAINTs

-- Enforce valid ranges and values for film attributes
ALTER TABLE film
MODIFY COLUMN rental_duration INT CHECK (rental_duration BETWEEN 2 AND 8), -- Rental duration must be between 2 and 8 days
MODIFY COLUMN rental_rate DECIMAL(4,2) CHECK (rental_rate BETWEEN 0.99 AND 6.99), -- Rental rate must be between $0.99 and $6.99
MODIFY COLUMN length INT CHECK (length BETWEEN 30 AND 200), -- Film length must be between 30 and 200 minutes
MODIFY COLUMN replacement_cost DECIMAL(5,2) CHECK (replacement_cost BETWEEN 5.00 AND 100.00), -- Replacement cost must be between $5.00 and $100.00
MODIFY COLUMN rating ENUM('PG', 'G', 'NC-17', 'PG-13', 'R'), -- Rating must be one of the approved values
MODIFY COLUMN special_features SET('Behind the Scenes', 'Commentaries', 'Deleted Scenes', 'Trailers'); -- Special features must be from the approved set

-- Enforce valid category names and uniqueness
ALTER TABLE category
MODIFY COLUMN name ENUM(
  'Animation', 'Comedy', 'Family', 'Foreign', 'Sci-Fi', 'Travel',
  'Children', 'Drama', 'Horror', 'Action', 'Classics', 'Games',
  'New', 'Documentary', 'Sports', 'Music'
) UNIQUE; -- Category name must be from the approved set and unique

-- Enforce valid active status for customers
ALTER TABLE customer
MODIFY COLUMN active TINYINT CHECK (active IN (0, 1)); -- Active must be either 0 (inactive) or 1 (active)

-- Enforce non-negative payment amounts
ALTER TABLE payment
MODIFY COLUMN amount DECIMAL(5,2) CHECK (amount >= 0); -- Payment amount must be zero or positive

-- Enforce valid rental dates
ALTER TABLE rental
MODIFY COLUMN rental_date DATETIME NOT NULL, -- Rental date must be present
MODIFY COLUMN return_date DATETIME; -- Return date must be a valid datetime (can be NULL if not returned yet)

-- Add primary key to film table
ALTER TABLE film
ADD PRIMARY KEY (film_id); -- film_id uniquely identifies each film

-- Add primary key to category table
ALTER TABLE category
ADD PRIMARY KEY (category_id); -- category_id uniquely identifies each category

-- Add composite key and foreign keys to film_category table
ALTER TABLE film_category
ADD PRIMARY KEY (film_id, category_id), -- Composite key ensures unique film-category pairs
ADD FOREIGN KEY (film_id) REFERENCES film(film_id), -- Links to film table
ADD FOREIGN KEY (category_id) REFERENCES category(category_id); -- Links to category table

-- Add composite key and foreign keys to film_actor table
ALTER TABLE film_actor
ADD PRIMARY KEY (actor_id, film_id), -- Composite key ensures unique actor-film pairs
ADD FOREIGN KEY (film_id) REFERENCES film(film_id), -- Links to film table
ADD FOREIGN KEY (actor_id) REFERENCES actor(actor_id); -- Links to actor table

-- Add foreign keys to rental table
ALTER TABLE rental
ADD FOREIGN KEY (inventory_id) REFERENCES inventory(inventory_id), -- Links to inventory table
ADD FOREIGN KEY (customer_id) REFERENCES customer(customer_id); -- Links to customer table

-- Add foreign keys to payment table
ALTER TABLE payment
ADD FOREIGN KEY (customer_id) REFERENCES customer(customer_id), -- Links to customer table
ADD FOREIGN KEY (rental_id) REFERENCES rental(rental_id); -- Links to rental table

-- Add foreign key to customer table
ALTER TABLE customer
ADD FOREIGN KEY (address_id) REFERENCES address(address_id); -- Links to address table


-- Query 1: Get average film length per category, sorted alphabetically
SELECT c.name AS category_name, ROUND(AVG(f.length), 2) AS average_length
FROM film f
JOIN film_category fc ON f.film_id = fc.film_id
JOIN category c ON fc.category_id = c.category_id
GROUP BY c.name -- Group by category to calculate average
ORDER BY c.name; -- Sort results alphabetically by category

-- Query 2: Find categories with longest and shortest average film lengths
SELECT CASE 
         WHEN avg_length = max_length THEN 'Longest' -- Label longest category
         WHEN avg_length = min_length THEN 'Shortest' -- Label shortest category
         ELSE NULL
       END AS type,
       category_name,
       ROUND(avg_length, 2) AS average_length
FROM (
    SELECT 
        c.name AS category_name,
        AVG(f.length) AS avg_length, -- Calculate average length per category
        MAX(AVG(f.length)) OVER () AS max_length, -- Find max average length
        MIN(AVG(f.length)) OVER () AS min_length -- Find min average length
    FROM category c
    JOIN film_category fc ON c.category_id = fc.category_id
    JOIN film f ON fc.film_id = f.film_id
    GROUP BY c.name
) AS stats
WHERE avg_length = max_length OR avg_length = min_length; -- Filter to longest and shortest only

-- Query 3: Find customers who rented Action but not Comedy or Classics
SELECT DISTINCT cu.customer_id, cu.first_name, cu.last_name
FROM customer cu
JOIN rental r ON cu.customer_id = r.customer_id
JOIN inventory i ON r.inventory_id = i.inventory_id
JOIN film_category fc ON i.film_id = fc.film_id
JOIN category c ON fc.category_id = c.category_id
WHERE c.name = 'Action' -- Must have rented Action
  AND cu.customer_id NOT IN (
    SELECT DISTINCT cu2.customer_id
    FROM customer cu2
    JOIN rental r2 ON cu2.customer_id = r2.customer_id
    JOIN inventory i2 ON r2.inventory_id = i2.inventory_id
    JOIN film_category fc2 ON i2.film_id = fc2.film_id
    JOIN category c2 ON fc2.category_id = c2.category_id
    WHERE c2.name IN ('Comedy', 'Classics') -- Exclude if rented Comedy or Classics
  );

-- Query 4: Find actor who appeared in the most English-language films
SELECT a.actor_id, a.first_name, a.last_name, COUNT(DISTINCT fa.film_id) AS film_count
FROM actor a
JOIN film_actor fa ON a.actor_id = fa.actor_id
JOIN film f ON fa.film_id = f.film_id
JOIN language l ON f.language_id = l.language_id
WHERE l.name = 'English' -- Only count English-language films
GROUP BY a.actor_id, a.first_name, a.last_name
ORDER BY film_count DESC; -- Sort by most

-- Query 5: Count distinct movies rented for exactly 10 days by Mike
SELECT COUNT(DISTINCT r.inventory_id) AS distinct_movies
FROM rental r
JOIN customer cu ON r.customer_id = cu.customer_id
JOIN inventory i ON r.inventory_id = i.inventory_id
JOIN film f ON i.film_id = f.film_id
WHERE cu.first_name = 'MIKE' -- Only rentals by Mike
  AND DATEDIFF(r.return_date, r.rental_date) = 10; -- Rented for exactly 10 days

-- Query 6: List actors in the movie with the largest cast
WITH cast_sizes AS (
    SELECT fa.film_id, COUNT(fa.actor_id) AS actor_count
    FROM film_actor fa
    GROUP BY fa.film_id -- Count actors per film
),
largest_cast AS (
    SELECT film_id
    FROM cast_sizes
    ORDER BY actor_count DESC -- Find film with most actors
    LIMIT 1
)
SELECT a.first_name, a.last_name
FROM actor a
JOIN film_actor fa ON a.actor_id = fa.actor_id
JOIN largest_cast lc ON fa.film_id = lc.film_id
ORDER BY a.last_name, a.first_name; -- Sort actors alphabetically