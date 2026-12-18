from app.db import pool,text
from pathlib import Path
import networkx as nx,time,json
q=Path('sql/06_business.sql').read_text().split('-- Q27')[1].split('\n',1)[1].split(';')[0]
with pool.connect() as c:
    start=time.perf_counter()
    rows=c.execute(text(q)).fetchall()
    sql_ms=(time.perf_counter()-start)*1000
    start=time.perf_counter()
    g=nx.DiGraph()
    for prior,later in c.execute(text('select prior,later from prereq')):
        g.add_edge(later,prior)
    assert nx.is_directed_acyclic_graph(g)
    build=(time.perf_counter()-start)*1000
    start=time.perf_counter()
    distance=nx.single_source_shortest_path_length(g,15)
    paths={tuple(p) for v in distance if v!=15 for p in nx.all_simple_paths(g,15,v)}
    traverse=(time.perf_counter()-start)*1000
    assert paths=={tuple(map(int,r[1].strip(',').split(','))) for r in rows}
    assert all(distance[r[0]]==r[3] for r in rows)
    print(json.dumps(dict(edges=g.number_of_edges(),paths=len(paths),distance=distance,sql_ms=sql_ms,build_ms=build,traverse_ms=traverse)))
