UPDATE users u
SET zip_code = v.zip_code,
    street = v.street,
    street_number = v.street_number,
    neighborhood = v.neighborhood,
    city = 'Pimenta',
    state = 'MG'
FROM (VALUES
  ('vitor@student.com',    '35585-000', 'Av. Aristides Garcia Leão', '120', 'Centro'),
  ('ana@student.com',      '35585-000', 'Av. Jair Leite',            '45',  'Centro'),
  ('bruno@student.com',    '35585-000', 'Av. Juscelino Kubitschek',  '310', 'Centro'),
  ('carla@student.com',    '35585-000', 'Rua Sete de Setembro',      '78',  'Centro'),
  ('daniela@student.com',  '35585-000', 'Rua Tiradentes',            '205', 'Centro'),
  ('eduardo@student.com',  '35585-000', 'Rua Minas Gerais',          '33',  'Centro'),
  ('fernanda@student.com', '35585-000', 'Rua Santa Rita',            '150', 'Centro'),
  ('gabriel@student.com',  '35585-000', 'Rua Dom Pedro II',          '62',  'Centro')
) AS v(email, zip_code, street, street_number, neighborhood)
WHERE u.email = v.email
  AND (u.zip_code IS NULL OR u.zip_code = '');
