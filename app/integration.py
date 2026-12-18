from app.events import consume,send,targets,stream
from app.api import *
from app.db import pool,text
import json
# 仅针对独立实验库。转专业后向两组各投递两次，验证重复消费。
s=3899
user={'staff':2,'registrar':True}
m=move('异动投影一致性',2,s)[0]['id']
decision(m,True,'同意',user)
send()
key,msg=cache.xrevrange(stream,count=1)[0]
out={k:[consume(k,msg),consume(k,msg)] for k in targets}
out.update(student=s,event=msg['id'],cohort=me(s)[0]['cohort_id'])
print(json.dumps(out))
