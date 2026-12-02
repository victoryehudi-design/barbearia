import { createClient } from "@supabase/supabase-js";
import { createHmac, timingSafeEqual } from "node:crypto";
const json=(d,s=200)=>new Response(JSON.stringify(d),{status:s,headers:{"content-type":"application/json"}});
function validSignature(req,paymentId,secret){
 const signature=req.headers.get("x-signature")||"",requestId=req.headers.get("x-request-id")||"";
 const parts=Object.fromEntries(signature.split(",").map(x=>x.trim().split("=")));
 if(!parts.ts||!parts.v1||!requestId)return false;
 const manifest=`id:${paymentId};request-id:${requestId};ts:${parts.ts};`;
 const digest=createHmac("sha256",secret).update(manifest).digest("hex");
 try{return timingSafeEqual(Buffer.from(digest),Buffer.from(parts.v1))}catch{return false}
}
export default async(req)=>{
 if(req.method!=="POST")return json({error:"Método não permitido"},405);
 try{
  const webhookSecret=Netlify.env.get("MERCADOPAGO_WEBHOOK_SECRET"),token=Netlify.env.get("MERCADOPAGO_ACCESS_TOKEN");
  if(!webhookSecret||!token)return json({error:"Confirmação de pagamentos temporariamente indisponível."},503);
  const url=Netlify.env.get("SUPABASE_URL"),secret=Netlify.env.get("SUPABASE_SECRET_KEY");
  if(!url||!secret)return json({error:"Webhook não configurado"},500);
  const u=new URL(req.url),body=await req.json(),paymentId=body.data?.id||u.searchParams.get("data.id");
  if(!paymentId)return json({received:true});
  if(!validSignature(req,String(paymentId),webhookSecret))return json({error:"Assinatura inválida"},401);
  const r=await fetch("https://api.mercadopago.com/v1/payments/"+encodeURIComponent(paymentId),{headers:{Authorization:"Bearer "+token}});
  const p=await r.json();if(!r.ok)return json({error:"Não foi possível validar o pagamento"},502);
  const sb=createClient(url,secret,{auth:{persistSession:false}}),{data:a,error}=await sb.from("appointments").select("*").eq("id",p.external_reference).single();
  if(error||!a)return json({error:"Reserva não localizada"},404);
  const paid=p.status==="approved"&&Number(p.transaction_amount)===Number(a.deposit_amount)&&p.currency_id==="BRL";
  if(paid){
   await sb.from("appointments").update({payment_status:"paid",status:"confirmed",provider_payment_id:String(p.id)}).eq("id",a.id);
   await sb.from("payments").upsert({appointment_id:a.id,provider:"mercadopago",provider_payment_id:String(p.id),amount:p.transaction_amount,status:"approved",raw_event:p},{onConflict:"provider_payment_id"});
  }else{
   await sb.from("payments").upsert({appointment_id:a.id,provider:"mercadopago",provider_payment_id:String(p.id),amount:p.transaction_amount||0,status:p.status||"unknown",raw_event:p},{onConflict:"provider_payment_id"});
  }
  return json({received:true,approved:paid});
 }catch{return json({error:"Falha ao processar webhook"},500)}
};
