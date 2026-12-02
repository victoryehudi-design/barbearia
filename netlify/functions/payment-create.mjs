import { createClient } from "@supabase/supabase-js";
const json=(d,s=200)=>new Response(JSON.stringify(d),{status:s,headers:{"content-type":"application/json"}});
export default async(req)=>{
 if(req.method!=="POST")return json({error:"Método não permitido"},405);
 try{
  const token=Netlify.env.get("MERCADOPAGO_ACCESS_TOKEN"),webhookSecret=Netlify.env.get("MERCADOPAGO_WEBHOOK_SECRET");
  if(!token||!webhookSecret)return json({error:"Pagamento online temporariamente indisponível. Nenhuma reserva foi criada."},503);
  const url=Netlify.env.get("SUPABASE_URL"),secret=Netlify.env.get("SUPABASE_SECRET_KEY");
  if(!url||!secret)throw new Error("Backend sem variáveis de ambiente.");
  const b=await req.json();
  if(!b.service_id||!b.customer_name||!b.customer_phone||!b.booking_date||!b.start_time)throw new Error("Preencha todos os campos.");
  if(String(b.customer_name).trim().length<3||String(b.customer_phone).replace(/\D/g,"").length<10)throw new Error("Nome ou telefone inválido.");
  const sb=createClient(url,secret,{auth:{persistSession:false}});
  const {data:rows,error}=await sb.rpc("create_booking",{p_service_id:b.service_id,p_name:String(b.customer_name).trim(),p_phone:String(b.customer_phone).trim(),p_date:b.booking_date,p_start:b.start_time});
  if(error)throw error;
  const a=Array.isArray(rows)?rows[0]:rows,origin=Netlify.env.get("SITE_URL")||new URL(req.url).origin;
  const response=await fetch("https://api.mercadopago.com/checkout/preferences",{method:"POST",headers:{Authorization:"Bearer "+token,"Content-Type":"application/json"},body:JSON.stringify({items:[{title:"Sinal de agendamento "+a.booking_code,quantity:1,currency_id:"BRL",unit_price:Number(a.deposit_amount)}],external_reference:a.id,notification_url:origin+"/.netlify/functions/payment-webhook",back_urls:{success:origin+"/?payment=return",failure:origin+"/?payment=failed",pending:origin+"/?payment=pending"},auto_return:"approved"})});
  const pref=await response.json();if(!response.ok)throw new Error(pref.message||"Falha ao criar pagamento.");
  await sb.from("appointments").update({payment_provider:"mercadopago",payment_url:pref.init_point}).eq("id",a.id);
  return json({booking_code:a.booking_code,payment_url:pref.init_point});
 }catch(e){return json({error:e.message||"Erro interno"},400)}
};
