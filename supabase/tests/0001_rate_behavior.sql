begin;
select array[private.hit_rate_limit('audit_test_20261202',2,60),private.hit_rate_limit('audit_test_20261202',2,60),private.hit_rate_limit('audit_test_20261202',2,60)] = array[true,true,false] as ok limit 1;
rollback;
