From: Amir Hosseini <me@amir.fyi>
Date: Tue, 01 Dec 2026 19:31:32 +0000
Subject: [PATCH net] tcp: avoid table_perturb overflow on single node hosts
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-tcp-perturb-kvmalloc-v1-1-deee7c745fa3@amir.fyi>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQ6CMBAFf4Xs2SZ0URP8FeOBloeuYmm2hZgQ/
 p2qx5lkZqUEFSS6VCspFkkyhQL2UJF/dOEOI31h4prPlmtrso8mQvOszryWdzeOkzeMpsfp6Nq
 WHZU0Kgb5/LZXCsh0+8s0uyd8/g5p23aPjf2VfQAAAA==
X-Change-ID: 20261201-tcp-perturb-kvmalloc-2e3de54b992b
To: Eric Dumazet <edumazet@kernel.org>, 
 Neal Cardwell <ncardwell@google.com>, Kuniyuki Iwashima <kuniyu@google.com>, 
 "David S. Miller" <davem@davemloft.net>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, Muchun Song <muchun.song@linux.dev>
Cc: Mike Rapoport <rppt@kernel.org>, netdev@vger.kernel.org, 
 linux-mm@kvack.org, Amir Hosseini <me@amir.fyi>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153508; l=3223;
 i=me@amir.fyi; s=archbox; h=from:subject:message-id;
 bh=Ai3HPZihEw+5Hz9flZcmgpEEsuAzaMDkx4DOoIO1QLg=;
 b=s3dhcGGtlkpw6JjlHaQas76jqCioUncm9Pi9ucGyfkkq9zBFvf7ZVYsGtKna1fpVZnZeMxyLA
 kQHzQf/1Ph3B/J65ekbusCaZjnbnRJxfbp2BCXSfIdrTGMA/rSwSVe5
X-Developer-Key: i=me@amir.fyi; a=ed25519;
 pk=YmuzvXl0k+J8pTqIG0kjwtCeJ1ggyIgBHm2jFmzNbeU=
X-Endpoint-Received: by B4 Relay for me@amir.fyi/archbox with auth_id=1620
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit e67b72b90b7e ("tcp: use alloc_large_system_hash() to
allocate table_perturb"), table_perturb is allocated with
alloc_large_system_hash(). On NUMA hosts it uses vmalloc(), but on
single node hosts it needs one contiguous 256KB block.

When there is no such block, for example after many HugeTLB pages were
reserved at boot, the table is made smaller without telling the caller.
__inet_hash_connect() still uses all INET_TABLE_PERTURB_SIZE entries,
so the first connect() writes past the end of the table.

I hit this on a single node QEMU guest with KASAN and
fail_page_alloc=1,100,1578,1. The table got half its size and the
kernel crashed in __inet_lookup_established().

Allocate the table the same way inet_ehash_locks_alloc() does. Use
vmalloc() on NUMA hosts as before, and kvmalloc() on other hosts. If
there is no contiguous block, kvmalloc() falls back to vmalloc().

The reproducer and testing were done with the help of Claude Code.

Fixes: e67b72b90b7e ("tcp: use alloc_large_system_hash() to allocate table_perturb")
Cc: stable@vger.kernel.org
Suggested-by: Mike Rapoport <rppt@kernel.org>
Link: https://lore.kernel.org/all/aw7fxwCeHX5jFYW1@kernel.org/
Signed-off-by: Amir Hosseini <me@amir.fyi>
---
Mike suggested kvmalloc_array() in the mm thread [1]. In 2022 Eric
preferred to spread this table over NUMA nodes [2], so this patch keeps
vmalloc() on NUMA hosts.

Since commit a06157804399 ("mm/vmalloc: request large order pages from
buddy allocator"), vmalloc() takes this table as one large page. So in
my 2 node test it stays on one node anyway, like the other boot time
hash tables.

[1] https://lore.kernel.org/all/20261123-mm-hash-low-limit-v1-1-8a803aa8ac70@amir.fyi/
[2] https://lore.kernel.org/all/CANn89iKeOfDNmy0zPWHctuUQMb4UTiGxza9j3QVMsjuXFmeuhQ@mail.gmail.com/
---
 net/ipv4/inet_hashtables.c | 19 +++++++++++++------
 1 file changed, 13 insertions(+), 6 deletions(-)

diff --git a/net/ipv4/inet_hashtables.c b/net/ipv4/inet_hashtables.c
index 860145d810ed..e6a531e1b2cf 100644
--- a/net/ipv4/inet_hashtables.c
+++ b/net/ipv4/inet_hashtables.c
@@ -1310,12 +1310,19 @@ void __init inet_hashinfo2_init(struct inet_hashinfo *h, const char *name,
 	}
 
 	/* this one is used for source ports of outgoing connections */
-	table_perturb = alloc_large_system_hash("Table-perturb",
-						sizeof(*table_perturb),
-						INET_TABLE_PERTURB_SIZE,
-						0, 0, NULL, NULL,
-						INET_TABLE_PERTURB_SIZE,
-						INET_TABLE_PERTURB_SIZE);
+	if (num_online_nodes() > 1) {
+		/* Use vmalloc() to allow NUMA policy to spread pages
+		 * on all available nodes if desired.
+		 */
+		table_perturb = vmalloc_array(INET_TABLE_PERTURB_SIZE,
+					      sizeof(*table_perturb));
+	}
+	if (!table_perturb)
+		table_perturb = kvmalloc_array(INET_TABLE_PERTURB_SIZE,
+					       sizeof(*table_perturb),
+					       GFP_KERNEL);
+	if (!table_perturb)
+		panic("TCP: failed to alloc table_perturb");
 }
 
 int inet_ehash_locks_alloc(struct inet_hashinfo *hashinfo)

---
base-commit: c712df600d056cc35ef7621e43c8e12513bae886
change-id: 20261201-tcp-perturb-kvmalloc-2e3de54b992b

Best regards,
--  
Amir Hosseini <me@amir.fyi>

