-- Atomic one-device license activation.
-- Requires public.rein_licenses from the REIN Admin schema migration.
create or replace function public.redeem_rein_license(p_key_hash text, p_device_hash text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_license public.rein_licenses%rowtype;
begin
  if p_key_hash is null or length(p_key_hash) <> 64 or
     p_device_hash is null or length(p_device_hash) <> 64 then
    return jsonb_build_object('valid', false, 'status', 'invalid', 'message', 'Invalid activation request.');
  end if;

  select * into v_license
  from public.rein_licenses
  where key_hash = p_key_hash
  for update;

  if not found then
    return jsonb_build_object('valid', false, 'status', 'invalid', 'message', 'License key not found.');
  end if;

  if v_license.status <> 'active' then
    return jsonb_build_object('valid', false, 'status', v_license.status, 'message', 'License is not active.');
  end if;

  if v_license.expires_at is not null and v_license.expires_at <= now() then
    update public.rein_licenses
      set status = 'expired', updated_at = now()
      where id = v_license.id;
    return jsonb_build_object('valid', false, 'status', 'expired', 'message', 'License has expired.');
  end if;

  if v_license.device_id_hash is not null and v_license.device_id_hash <> p_device_hash then
    return jsonb_build_object('valid', false, 'status', 'device_mismatch', 'message', 'This license is already bound to another device. Contact REIN Admin for a device reset.');
  end if;

  if v_license.device_id_hash is null then
    update public.rein_licenses
      set device_id_hash = p_device_hash, updated_at = now()
      where id = v_license.id;
  end if;

  return jsonb_build_object(
    'valid', true,
    'status', 'active',
    'message', 'License verified. This device is authorized.',
    'expires_at', v_license.expires_at
  );
end;
$$;

revoke all on function public.redeem_rein_license(text, text) from public, anon, authenticated;
grant execute on function public.redeem_rein_license(text, text) to service_role;
