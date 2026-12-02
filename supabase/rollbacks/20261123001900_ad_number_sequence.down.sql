-- 0019 rollback
CREATE OR REPLACE FUNCTION public.generate_ad_number()
 RETURNS trigger
 LANGUAGE plpgsql
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  new_number int4;
    tries int := 0;
    BEGIN
      IF NEW.ad_number IS NOT NULL THEN
          RETURN NEW;
            END IF;
              LOOP
                  new_number := floor(random() * 90000 + 10000)::int4;
                      EXIT WHEN NOT EXISTS (SELECT 1 FROM requests WHERE ad_number = new_number);
                          tries := tries + 1;
                              IF tries > 20 THEN
                                    RAISE EXCEPTION 'فشل توليد رقم إعلان فريد بعد عدة محاولات';
                                        END IF;
                                          END LOOP;
                                            NEW.ad_number := new_number;
                                              RETURN NEW;
                                              END;
                                              $function$
;
grant execute on function public.generate_ad_number() to public,anon,authenticated,service_role;
drop sequence if exists public.ad_number_seq;
