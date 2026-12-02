import { withSupabase } from "@supabase/server";

const env = {
  url: Netlify.env.get("SUPABASE_URL"),
  publishableKeys: { default: Netlify.env.get("SUPABASE_PUBLISHABLE_KEY") },
  secretKeys: { default: Netlify.env.get("SUPABASE_SECRET_KEY") },
  jwks: new URL(Netlify.env.get("SUPABASE_JWKS_URL")),
};

export default withSupabase({ auth: "user", env, cors: "disabled" }, async (_req, ctx) => {
  if (ctx.userClaims?.appMetadata?.role !== "barber_admin") {
    return Response.json({ error: "Acesso restrito à equipe da barbearia." }, { status: 403 });
  }
  return Response.json({ ok: true, user: { id: ctx.userClaims.id, email: ctx.userClaims.email ?? null } });
});