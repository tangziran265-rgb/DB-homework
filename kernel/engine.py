"""固定槽数据页。严格两阶段行锁，事务内记录修改前副本。"""
from threading import Lock
from copy import deepcopy
from contextlib import contextmanager

EMPTY = object()
class Busy(Exception):pass

class Page:
    def __init__(self,size):
        self.slots=[EMPTY]*size

class Store:
    def __init__(self,size=64):
        if size<1: raise ValueError('page size')
        self.size=size
        self.pages={}
        self.locks={}
        self.mutex=Lock()

    @contextmanager
    def transaction(self):
        tx=Transaction(self)
        try:
            yield tx
        except BaseException:
            tx.finish(False)
            raise
        else:
            tx.finish(True)

class Transaction:
    def __init__(self,store):
        self.db=store
        self.held={}
        self.undo=[]
        self.active=True
    def locate(self,key):
        if not self.active:raise RuntimeError('closed')
        if not isinstance(key,int) or key<0:raise ValueError('key')
        if key not in self.held:
            with self.db.mutex:
                lock=self.db.locks.setdefault(key,Lock())
            if not lock.acquire(False):raise Busy(key)
            self.held[key]=lock
        page,index=divmod(key,self.db.size)
        with self.db.mutex:
            if page not in self.db.pages:self.db.pages[page]=Page(self.db.size)
            return self.db.pages[page],index
    def get(self,key):
        p,i=self.locate(key)
        if p.slots[i] is EMPTY:raise KeyError(key)
        return deepcopy(p.slots[i])
    def write(self,key,value,insert=False):
        p,i=self.locate(key)
        old=p.slots[i]
        if (old is EMPTY)!=insert:raise KeyError(key)
        self.undo.append((p,i,old))
        p.slots[i]=EMPTY if value is EMPTY else deepcopy(value)
    def insert(self,key,value):self.write(key,value,True)
    def update(self,key,value):self.write(key,value)
    def delete(self,key):self.write(key,EMPTY)
    def finish(self,commit):
        if not self.active: return
        if not commit:
            for p,i,v in reversed(self.undo):p.slots[i]=v
        self.undo.clear()
        self.active=False
        for lock in self.held.values():lock.release()
        self.held.clear()
