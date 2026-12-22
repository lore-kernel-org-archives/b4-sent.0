From: Weidong Wang <weidongw@illinois.edu>
Date: Tue, 22 Dec 2026 17:28:34 -0600
Subject: [PATCH net] net: dsa: sja1105: clear bridge PVID when the VLAN
 loses the PVID flag
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-kbug-l1929-v1-1-35621a8c849c@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAKEHK2sC/yWMzQqDMBAGX0W+cwPJ+hPsq5Qeqq66tkRJVATx3
 U31OAMzOwJ74YBnssPzKkFGF8E8EtT9x3WspIkM0lQYIlLfaunUz5RUKm0zXWhrLKc5YjB5bmW
 7Zi84nvG+ZViqgev5v8FxnCWwDCNzAAAA
X-Change-ID: 20261222-kbug-l1929-074060717e35
To: Vladimir Oltean <olteanv@gmail.com>
Cc: Andrew Lunn <andrew@lunn.ch>, "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Florian Fainelli <f.fainelli@gmail.com>, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797982113; l=2370;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=ZwpCn8F4/fKRskEkg/HHmeUaUARDJmJyLJ8C/Yoloqc=;
 b=1D4Xjk6DGt/JSZmruZPjyUuREex2cTclOVlg7fJEUVC6pQcBqJ4Y9EyN9NoFyS8qga0hF2md5
 poQ2e0gYFKEC9KaV310MPlR2wycffGKT8GD/+DsLQDAdj469/qnn0Xe
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

sja1105_bridge_vlan_add() only updates bridge_pvid[port] when the VLAN
has BRIDGE_VLAN_INFO_PVID. After "bridge vlan add dev swp0 vid 1" drops
the PVID flag from VLAN 1, or VLAN 1 is deleted and re-added without
it, sja1105_commit_pvid() still programs VID 1 as the port PVID. The
port is a member of VID 1, so untagged frames keep being accepted and
forwarded instead of dropped.

Reset bridge_pvid[port] to 0 when the current PVID is re-added without
the PVID flag, and always drop untagged frames when the bridge PVID is
0, since the 8021q module can make the port a member of VID 0.

Found by a static analysis tool.

Fixes: bef0746cf4cc ("net: dsa: sja1105: make sure untagged packets are dropped on ingress ports with no pvid")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/dsa/sja1105/sja1105_main.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/dsa/sja1105/sja1105_main.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/drivers/net/dsa/sja1105/sja1105_main.c b/drivers/net/dsa/sja1105/sja1105_main.c
index 06be555b0835..d6592439580d 100644
--- a/drivers/net/dsa/sja1105/sja1105_main.c
+++ b/drivers/net/dsa/sja1105/sja1105_main.c
@@ -146,7 +146,10 @@ static int sja1105_commit_pvid(struct dsa_switch *ds, int port)
 
 		match = sja1105_is_vlan_configured(priv, pvid);
 
-		if (match < 0 || !(vlan[match].vmemb_port & BIT(port)))
+		/* A bridge pvid of 0 means there is no pvid. VID 0 may still
+		 * be a member VLAN, added by the 8021q module.
+		 */
+		if (!pvid || match < 0 || !(vlan[match].vmemb_port & BIT(port)))
 			drop_untagged = true;
 	}
 
@@ -2522,6 +2525,8 @@ static int sja1105_bridge_vlan_add(struct dsa_switch *ds, int port,
 
 	if (vlan->flags & BRIDGE_VLAN_INFO_PVID)
 		priv->bridge_pvid[port] = vlan->vid;
+	else if (priv->bridge_pvid[port] == vlan->vid)
+		priv->bridge_pvid[port] = 0;
 
 	return sja1105_commit_pvid(ds, port);
 }

---
base-commit: 8092f60a2062c617212ef365fc78259a89286a02
change-id: 20261222-kbug-l1929-074060717e35

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

