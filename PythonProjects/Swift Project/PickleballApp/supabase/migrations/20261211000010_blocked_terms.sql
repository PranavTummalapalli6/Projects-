-- Word list for private.moderate_text(). 'mask' = replaced with asterisks; 'block' = message refused and the
-- sender muted from the court board for one hour. Terms are stored leet-normalized (letters only).
-- collapse_ok = also match with repeated letters squeezed (off where squeezing would create a real word);
-- substring_match = also match inside longer words (only for long, unambiguous terms).
-- Extend with: insert into private.blocked_terms values (...) on conflict (term) do update set ...;
set search_path = public, extensions;

insert into private.blocked_terms (term, severity, collapse_ok, substring_match) values
  -- profanity: masked
  ('fuck', 'mask', true, true), ('motherfucker', 'mask', true, true), ('shit', 'mask', true, true),
  ('bullshit', 'mask', true, true), ('bitch', 'mask', true, true), ('asshole', 'mask', true, true),
  ('arsehole', 'mask', true, true), ('dumbass', 'mask', true, false), ('jackass', 'mask', true, false),
  ('bastard', 'mask', true, false), ('dick', 'mask', true, false), ('dickhead', 'mask', true, true),
  ('piss', 'mask', true, false), ('pissed', 'mask', true, false), ('cock', 'mask', true, false),
  ('twat', 'mask', true, false), ('wanker', 'mask', true, false), ('bollocks', 'mask', true, false),
  ('prick', 'mask', true, false), ('douche', 'mask', true, false), ('douchebag', 'mask', true, false),
  ('arse', 'mask', false, false),
  -- slurs, derogatory terms and self-harm taunts: blocked + 1-hour mute
  ('nigger', 'block', false, true), ('nigga', 'block', true, true), ('niggers', 'block', false, true),
  ('faggot', 'block', true, true), ('fag', 'block', true, false), ('fags', 'block', true, false),
  ('dyke', 'block', true, false), ('tranny', 'block', true, true), ('shemale', 'block', true, true),
  ('retard', 'block', true, false), ('retards', 'block', true, false), ('retarded', 'block', true, false),
  ('spic', 'block', true, false), ('spics', 'block', true, false), ('chink', 'block', true, false),
  ('chinks', 'block', true, false), ('kike', 'block', true, false), ('kikes', 'block', true, false),
  ('gook', 'block', true, false), ('gooks', 'block', true, false), ('coon', 'block', true, false),
  ('coons', 'block', true, false), ('wetback', 'block', true, true), ('beaner', 'block', true, false),
  ('beaners', 'block', true, false), ('raghead', 'block', true, true), ('towelhead', 'block', true, true),
  ('paki', 'block', true, false), ('pakis', 'block', true, false), ('cunt', 'block', true, true),
  ('whore', 'block', true, true), ('slut', 'block', true, false), ('sluts', 'block', true, false),
  ('kys', 'block', true, false), ('killyourself', 'block', true, true), ('heilhitler', 'block', true, true)
on conflict (term) do update set severity = excluded.severity, collapse_ok = excluded.collapse_ok,
  substring_match = excluded.substring_match;
