import { createClient } from "@supabase/supabase-js";

export default async (request) => {
  if (request.method !== "GET") {
    return Response.json({ error: "Método não permitido." }, { status: 405 });
  }

  const authorization = request.headers.get("authorization") || "";
  const accessToken = authorization.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!accessToken) {
    return Response.json({ error: "Sessão não encontrada. Entre novamente." }, { status: 401 });
  }

  const url = Netlify.env.get("SUPABASE_URL");
  const key = Netlify.env.get("SUPABASE_PUBLISHABLE_KEY");
  if (!url || !key) {
    console.error("Configuração Supabase ausente na função staff-auth.");
    return Response.json({ error: "Configuração de autenticação indisponível." }, { status: 500 });
  }

  const supabase = createClient(url, key, {
    auth: {
      autoRefreshToken: false,
      persistSession: false,
      detectSessionInUrl: false,
    },
  });

  const { data, error } = await supabase.auth.getUser(accessToken);
  if (error || !data?.user) {
    return Response.json({ error: "Sessão inválida ou expirada. Entre novamente." }, { status: 401 });
  }

  if (data.user.app_metadata?.role !== "barber_admin") {
    return Response.json({ error: "Este usuário não tem permissão de profissional." }, { status: 403 });
  }

  return Response.json({
    ok: true,
    user: { id: data.user.id, email: data.user.email ?? null },
  });
};
