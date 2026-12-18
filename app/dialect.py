from sqlalchemy.dialects.postgresql.psycopg2 import PGDialect_psycopg2
from sqlalchemy.pool import NullPool
import redis

class Gauss(PGDialect_psycopg2):
    supports_statement_cache = True
    def _get_server_version_info(self, connection):
        # 使用实际连接的协议兼容版本，完整产品版本由 SELECT version() 采集。
        v = connection.connection.server_version
        return v//10000, (v//100)%100, v%100
