import { createClient } from 'npm:@supabase/supabase-js@2'
const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type' }
const res = (b: unknown, status = 200) => Response.json(b, { status, headers: cors })

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors })
  const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!)
  const { data: { user } } = await db.auth.getUser((req.headers.get('Authorization') ?? '').replace('Bearer ', ''))
  if (!user) return res({ erro: 'Inicie sessão.' }, 401)
  const { data: eu } = await db.from('perfis').select('ativo,trocar_senha,funcoes(funcao)').eq('id', user.id).single()
  const minhas: string[] = eu?.funcoes?.map((f: { funcao: string }) => f.funcao) ?? []
  const director = minhas.includes('diretor_geral')
  if (!eu?.ativo || eu.trocar_senha || !(director || minhas.includes('secretaria') || minhas.includes('admin_tecnico')))
    return res({ erro: 'Sem autorização.' }, 403)

  const { nome, utilizador, funcao = 'professor' } = await req.json().catch(() => ({}))
  if (!nome?.trim() || !/^[a-z0-9._-]{3,30}$/.test(utilizador ?? '')) return res({ erro: 'Dados inválidos.' }, 400)
  if (!director && !['professor', 'coord_turno', 'coord_classe'].includes(funcao))
    return res({ erro: 'Só o Director Geral atribui essa função.' }, 403)

  const senha = 'Srs-' + crypto.randomUUID().slice(0, 10)
  const { data, error } = await db.auth.admin.createUser({ email: `${utilizador}@srs.local`, password: senha, email_confirm: true })
  if (error) return res({ erro: 'Não foi possível criar: o utilizador já existe?' }, 400)
  const id = data.user.id
  const p = await db.from('perfis').insert({ id, nome: nome.trim(), utilizador })
  const f = p.error ? p : await db.from('funcoes').insert({ perfil_id: id, funcao })
  if (f.error) { await db.auth.admin.deleteUser(id); return res({ erro: 'Não foi possível criar a conta.' }, 400) }
  return res({ utilizador, senhaTemporaria: senha })
})
