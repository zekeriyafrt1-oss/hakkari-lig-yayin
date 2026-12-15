-- Deneme verisi (isteğe bağlı)
insert into public.teams (name, short_name) values
  ('Hakkari Gençlik', 'HGS'), ('Yüksekova Spor', 'YKS'),
  ('Şemdinli Spor', 'ŞMD'), ('Çukurca Spor', 'ÇKR')
on conflict (name) do nothing;
