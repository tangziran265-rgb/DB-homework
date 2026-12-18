from app.db import pool,text
from app.measure import batch
import json

def attempt(i):
    with pool.begin() as c:
        return c.execute(text('select choose_course(:s,2)'),dict(s=i+501)).scalar()

with pool.connect() as c:
    assert c.execute(text('select seats from offering where id=2')).scalar()==100
out=batch(500,500,attempt)
with pool.begin() as c:
    out["rows"]=c.execute(text("select count(*) from enrollment where term_id=20271 and offering_id=2 and state='选课'")).scalar()
    out["seats"]=c.execute(text("select seats from offering where id=2")).scalar()
    assert out['rows']+out['seats']==100 and out['seats']>=0
    c.execute(text("update enrollment set state='退课',dropped=current_timestamp where term_id=20271 and offering_id=2 and state='选课'"))
print(json.dumps(out))
