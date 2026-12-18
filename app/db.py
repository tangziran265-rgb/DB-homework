import os, json, random, time, functools
from contextvars import ContextVar
from sqlalchemy import create_engine, text
from sqlalchemy.dialects import registry
from sqlalchemy.pool import NullPool
import redis
registry.register("postgresql.gauss", "app.dialect" if __package__ else "dialect", "Gauss")
def engine(direct=False, size=10):
    url = os.environ["DATABASE_URL"].replace("postgresql+psycopg2:", "postgresql+gauss:")
    opts = dict(poolclass=NullPool) if direct else dict(pool_size=size,max_overflow=2,pool_timeout=8,pool_recycle=900)
    return create_engine(url, future=True, connect_args={"connect_timeout":5}, **opts)

pool = engine()
cache = redis.Redis.from_url(os.environ["REDIS_URL"],decode_responses=True,socket_timeout=1)
active = ContextVar("connection",default=None)

def transaction(fn):
    @functools.wraps(fn)
    def wrap(*args,**kwargs):
        if active.get() is not None:
            return fn(*args,**kwargs)
        with pool.begin() as db:
            token = active.set(db)
            try:
                return fn(*args,**kwargs)
            finally:
                active.reset(token)
    return wrap

def query(sql, **params):
    r = active.get().execute(text(sql),params)
    return [dict(row) for row in r.mappings()] if r.returns_rows else r.rowcount

def cached(key, loader):
    # 目录和计划只缓存公共字段，空值短期缓存。锁到期后使用令牌核对持有者。
    try:
        raw=cache.get(key)
        if raw is not None:
            return json.loads(raw)
        lock=cache.lock(key+":lock", timeout=6, blocking_timeout=2)
        if not lock.acquire():
            return loader()
        try:
            raw=cache.get(key)
            if raw is not None:
                return json.loads(raw)
            value=loader()
            cache.setex(key,300+random.randint(0,60) if value else 20,json.dumps(value,default=str))
            return value
        finally:
            lock.release()
    except redis.RedisError:
        return loader()
