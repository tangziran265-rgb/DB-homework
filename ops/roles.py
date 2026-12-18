"""在专用实例上通过本机 gsql 创建有随机密码的实验身份，运行后禁止直接登录。"""
import os,subprocess,secrets,psycopg2
views='student lect advisor secretary dean dorm cash admin office'.split()
def run(sql):
    subprocess.run(['gsql','-p',os.environ['PGPORT'],'-d','campus','-v','ON_ERROR_STOP=1'],input=sql,text=True,stdout=subprocess.DEVNULL,check=True)
users={'r_'+('stu' if v=='student' else v):('Tx7_'+secrets.token_hex(10),v) for v in views}
for u,(p,_) in users.items():
    run(f"create user {u} password '{p}';")
subprocess.run(['gsql','-1','-p',os.environ['PGPORT'],'-d','campus','-v','ON_ERROR_STOP=1','-f','sql/09_access.sql'],stdout=subprocess.DEVNULL,check=True)
for u,(p,v) in users.items():
    c=psycopg2.connect(host='127.0.0.1',port=os.environ['PGPORT'],user=u,password=p,dbname='campus')
    c.autocommit=True
    cur=c.cursor()
    for sql in [f'select count(*) from registry.v_{v}', 'select identity_no from registry.student limit 1']+(['select count(id),max(id) from registry.student'] if u=='r_stu' else []):
        try:
            cur.execute(sql)
            print(u,sql,cur.fetchone())
        except psycopg2.Error as e:print(u,sql,e.pgcode)
    c.close()
    run(f'alter role {u} nologin;')
