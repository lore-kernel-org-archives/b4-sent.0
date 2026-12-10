From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 09 Dec 2026 18:31:24 -0600
Subject: [PATCH net v2] net: dsa: sja1105: Limit the bridge ageing time to
 the MAXAGE range
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-kbug-l1930-v2-1-ff14145280ce@illinois.edu>
X-B4-Tracking: v=1; b=H4sIANzyGWsC/22NzQ6CMBCEX4Xs2Zpu+Ql68j0MhxYWWCXFtNBoS
 N/dglePM/nmmw08OSYP12wDR4E9zzYFdcqgHbUdSHCXMiipKlSyEk+zDmLCSy5FUedY67owlda
 QBi9HPb8P2R0sLdD8Sr+aB7XLrtmxkf0yu89xGfCA/9kDChSlUUSlxF6q9sbTxHZmf6ZuhSbG+
 AVqvJlRvgAAAA==
X-Change-ID: 20261206-kbug-l1930-48318a84b6aa
To: Vladimir Oltean <olteanv@gmail.com>, Andrew Lunn <andrew@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>
Cc: Eric Dumazet <edumazet@kernel.org>, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796862686; l=2062;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=wn0NDaBA/87vGKPVrJPUNtY5A6USoISWODa4fCbrAUk=;
 b=zfqW/5ontb3W/4cQ4fAVuN9juwRhNuB5yUMjlY+mlhwoyIyX/L+9PwixDSpN0a09sIjFR30NH
 nQKvKPUhF+0AkPgJfcu80rAQGqKC8EQKefwcDUnPGTgvH2/zeB/1iuo
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

sja1105_set_ageing_time() stores the ageing time in units of 10 ms in
the 15-bit MAXAGE field, but the driver does not set an ageing time
limit, so the DSA core accepts any value. An ageing time above 327.67
s triggers a WARN in __pack() and is truncated to a much shorter one,
or to zero, while the request succeeds.

Set ageing_time_max so that the core rejects such values with -ERANGE.
Values that no longer fit the unsigned int millisecond value passed by
dsa_port_ageing_time() still wrap before the check, which is a
separate issue in the core.

Found by a static analysis tool.

Fixes: 8456721dd4ec ("net: dsa: sja1105: Add support for configuring address ageing time")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
Changes in v2:
- Reword the commit message: the limit does not cover values that wrap in dsa_port_ageing_time() (Sashiko review)
- v1: https://lore.kernel.org/all/20261206-kbug-l1930-v1-1-5b2ee501f02c@illinois.edu/

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/dsa/sja1105/sja1105_main.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/dsa/sja1105/sja1105_main.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/net/dsa/sja1105/sja1105_main.c b/drivers/net/dsa/sja1105/sja1105_main.c
index 06be555b0835..a99a43fc57fb 100644
--- a/drivers/net/dsa/sja1105/sja1105_main.c
+++ b/drivers/net/dsa/sja1105/sja1105_main.c
@@ -3100,6 +3100,9 @@ static int sja1105_setup(struct dsa_switch *ds)
 	ds->mtu_enforcement_ingress = true;
 	ds->assisted_learning_on_cpu_port = true;
 
+	/* MAXAGE is a 15-bit field in units of 10 ms */
+	ds->ageing_time_max = 0x7fff * 10;
+
 	return 0;
 
 out_devlink_teardown:

---
base-commit: 007722b8211f7b34fdf21b1e6a9c32497633ea29
change-id: 20261206-kbug-l1930-48318a84b6aa

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

