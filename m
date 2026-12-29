From: Weidong Wang <weidongw@illinois.edu>
Date: Tue, 29 Dec 2026 12:58:25 -0600
Subject: [PATCH net] mlxsw: pci: Fix DMA page leak on MAP_FA failure in
 fw_area_init()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-kbug-l1294-v1-1-44d9eaa54d50@illinois.edu>
X-B4-Tracking: v=1; b=H4sIANECNGsC/yWMQQqDMBQFryJvbcB8g9ZeRVwY+6O/lSiJloJ49
 6Z1OQMzByIH4Yh7diDwW6IsPoHOMwxT70dW8kgMKqjSRDf1svuoZk2NUU6bomZylkqDFKyBnXz
 +sxaeN3SXjLt98rD9NjjPL7I747dzAAAA
X-Change-ID: 20261228-kbug-l1294-f1407e2fb234
To: Ido Schimmel <idosch@nvidia.com>, Petr Machata <petrm@nvidia.com>
Cc: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Jiri Pirko <jiri@resnulli.us>, netdev@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798570705; l=1608;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=2PKB/q7lBGdt9G65o1y6SIvPDWnP/hDu/usIHZ3N+iQ=;
 b=gxb1k6wGFafcBT/MrECqBJQN1VshqeLNpn8iy9t0/yYXJPrysn3wfOF/kr9vRPHBA1qeuvAWi
 4+MMkIOLCaTCDPp0FLt/UX3E5NrPI5kgid5QSJ8yID3Wf8wCpjxh+w0
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If mlxsw_cmd_map_fa() fails inside the loop of mlxsw_pci_fw_area_init(),
the error path frees pages 0 to i - 1, but page i is already allocated
and is leaked. Increment i before the jump so that it is freed too.

Found by a static analysis tool.

Fixes: 3e2206da73e3 ("mlxsw: pci: Limit number of entries being sent in single MAP_FA cmd")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code),
then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/ethernet/mellanox/mlxsw/pci.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/ethernet/mellanox/mlxsw/pci.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/net/ethernet/mellanox/mlxsw/pci.c b/drivers/net/ethernet/mellanox/mlxsw/pci.c
index dc6cad5637d6..38ca1f81c811 100644
--- a/drivers/net/ethernet/mellanox/mlxsw/pci.c
+++ b/drivers/net/ethernet/mellanox/mlxsw/pci.c
@@ -1730,8 +1730,10 @@ static int mlxsw_pci_fw_area_init(struct mlxsw_pci *mlxsw_pci, char *mbox,
 		mlxsw_cmd_mbox_map_fa_log2size_set(mbox, nent, 0); /* 1 page */
 		if (++nent == MLXSW_CMD_MAP_FA_VPM_ENTRIES_MAX) {
 			err = mlxsw_cmd_map_fa(mlxsw_pci->core, mbox, nent);
-			if (err)
+			if (err) {
+				i++;
 				goto err_cmd_map_fa;
+			}
 			nent = 0;
 			mlxsw_cmd_mbox_zero(mbox);
 		}

---
base-commit: ad79671d21a84fd27629175d1b19eca6758363bb
change-id: 20261228-kbug-l1294-f1407e2fb234

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

