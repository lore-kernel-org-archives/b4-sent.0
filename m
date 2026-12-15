From: Zijie Zhao <zzjas98@gmail.com>
Date: Tue, 15 Dec 2026 16:24:55 -0600
Subject: [PATCH net] net: thunderx: Free the RBDR page cache array on
 teardown
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-kbug-l3390-v1-1-b5ef623e80df@gmail.com>
X-B4-Tracking: v=1; b=H4sIADa+IWsC/yWMQQqDMBQFryJvbcAkKMSrFBfq/+rXEkuipSDe3
 ViXMzBzIHIQjqizA4G/EmX1CXSeoZ9aP7ISSgxTmEobXaql20f1ttYVikjbksg5Ry1S8Ak8yO8
 /e8HzhuaRce9m7rd7g/O8AMfBU9BzAAAA
X-Change-ID: 20261215-kbug-l3390-dd135dd999da
To: Sunil Goutham <sgoutham@marvell.com>
Cc: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 netdev@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797373494; l=1466;
 i=zzjas98@gmail.com; s=20261209; h=from:subject:message-id;
 bh=6rXwpHSJtaIEUxhCLCm9dEU82z9J6Z8shnPZSPHZYWI=;
 b=FOq307CFepQLd7jsJcpqZyF7Dy2+KwjbGf5OoOqHckAFzqq/cauUpsVBu2QyJclXWqVtuXGhK
 4QpClhtgtYIA9w9V/X62apRCS9EfesO7xhrSWgC/E+1Hfc1gi40cqGQ
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=HjBxYGLAafapgD/ZkFAPuZPQft4Em3KsG+24pbfhdm4=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261209 with auth_id=1816
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nicvf_init_rbdr() allocates rbdr->pgcache each time the queue set is
enabled, but nicvf_free_rbdr() only drops the page references held in
it and never frees the array, so it leaks on every RBDR teardown. Free
it in nicvf_free_rbdr().

Found by a static analysis tool.

Fixes: 5836b4429777 ("net: thunderx: Support for page recycling")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/ethernet/cavium/thunder/nicvf_queues.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/ethernet/cavium/thunder/nicvf_queues.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/net/ethernet/cavium/thunder/nicvf_queues.c b/drivers/net/ethernet/cavium/thunder/nicvf_queues.c
index 3ffa672ca29f..8ebfe0395c38 100644
--- a/drivers/net/ethernet/cavium/thunder/nicvf_queues.c
+++ b/drivers/net/ethernet/cavium/thunder/nicvf_queues.c
@@ -369,6 +369,7 @@ static void nicvf_free_rbdr(struct nicvf *nic, struct rbdr *rbdr)
 		}
 		head++;
 	}
+	kfree(rbdr->pgcache);
 
 	/* Free RBDR ring */
 	nicvf_free_q_desc_mem(nic, &rbdr->dmem);

---
base-commit: a6beb9999c18f98613e49465ff52132969d5f5e1
change-id: 20261215-kbug-l3390-dd135dd999da

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

