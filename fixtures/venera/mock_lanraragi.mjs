// 只为验证「Venera 适配器 + 真实源脚本」能跑：按 Lanraragi 的 API 形状返回虚构数据。
import http from 'node:http';
const archives=Array.from({length:12},(_,i)=>({arcid:'a'+(i+1),title:'虚构档案 '+(i+1),filename:'f'+i+'.zip',tags:'artist:某人,parody:某作,rating:4,date_added:2026-11-0'+(i%9+1),pagecount:20+i,isnew:'true',extension:'zip'}));
http.createServer((req,res)=>{
  const u=new URL(req.url,'http://x');
  const send=(o,code=200)=>{res.writeHead(code,{'content-type':'application/json'});res.end(JSON.stringify(o))};
  if(u.pathname==='/api/search'){
    const start=Number(u.searchParams.get('start')||0);
    const page=archives.slice(start,start+10);
    return send({data:page,recordsFiltered:archives.length,draw:1});
  }
  if(u.pathname==='/api/categories') return send([{id:'1',name:'Default',search:''}]);
  if(/^\/api\/archives\/[^/]+\/metadata$/.test(u.pathname)){
    const id=u.pathname.split('/')[3]; const a=archives.find(x=>x.arcid===id)||archives[0];
    return send({id,title:a.title,tags:a.tags+',series:某系列',pagecount:a.pagecount,extension:'zip'});
  }
  if(/^\/api\/archives\/[^/]+\/files$/.test(u.pathname)){
    return send({pages:['/api/archives/x/page1','/api/archives/x/page2','/api/archives/x/page3']});
  }
  send({error:'not found'},404);
}).listen(8799,'127.0.0.1',()=>console.log('listening'));
