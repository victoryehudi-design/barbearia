import { createClient } from "@supabase/supabase-js";
const json=(d,s=200)=>new Response(JSON.stringify(d),{status:s,headers:{"content-type":"application/json"}});
export default async(req)=>{
 if(req.method!=="POST")return json({error:"Método não permitido"},405);
 try{
  const {phone,code}=await req.json();
  if(!phone||!code||String(code).length>20||String(phone).length>30)return json({error:"Informe telefone e código válidos."},400);
  const url=Netlify.env.get("SUPABASE_URL"),secret=Netlify.env.get("SUPABASE_SECRET_KEY");
  if(!url||!secret)throw new Error("Backend sem configuração do Supabase.");
  const sb=createClient(url,secret,{auth:{persistSession:false}});
  const {data,error}=await sb.rpc("lookup_booking",{p_phone:String(phone),p_code:String(code)});
  if(error)throw error;
  return json({booking:data?.[0]||null});
 }catch(e){return json({error:"Não foi possível consultar a reserva."},400)}
};