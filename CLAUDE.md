# Claude_IP

Orchestration and rules: `.agents/Claude_IP.md`. Current state: `.agents/handoff.md` (read its
top sections first).

## On a csun.edu host: check the queue first

If the hostname ends in `csun.edu`, read `.agents/handoff.md`, section **"csun.edu: DO THESE
FIRST"**, before any other work. Each item there is a re-verification of signed-off code that
can only run on csun.edu (VCS, Xcelium, VC Formal, SpyGlass, Design Compiler, PrimeTime).
Tell the user what is queued and run it (or ask which to run first). When an item passes,
update the records it names and remove it from the list.
