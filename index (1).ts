import { createClient } from 'npm:@supabase/supabase-js@2'
const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type' }
const res = (b: unknown, status = 200) => Response.json(b, { status, headers: cors })

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors })
  const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!)
  const { data: { user } } = await db.auth.getUser((req.headers.get('Authorization') ?? '').replace('Bearer ', ''))
  if (!user) return res({ erro: 'Inicie sessão.' }, 401)
  const { senha } = await req.json().catch(() => ({}))
  if (typeof senha !== 'string' || senha.length < 8 || !/\p{L}/u.test(senha) || !/\d/.test(senha))
    return res({ erro: 'Use 8 caracteres ou mais, com letras e números.' }, 400)
  const { error } = await db.auth.admin.updateUserById(user.id, { password: senha })
  if (error) return res({ erro: 'Não foi possível trocar a senha. Escolha outra.' }, 400)
  await db.from('perfis').update({ trocar_senha: false }).eq('id', user.id)
  return res({ ok: true })
})
