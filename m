From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 30 Dec 2026 21:59:15 -0600
Subject: [PATCH net v2] mlxsw: pci: Fix MAP_FA error path in
 mlxsw_pci_fw_area_init()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-kbug-l1294-v2-1-8d4a95134fc3@illinois.edu>
X-B4-Tracking: v=1; b=H4sIABLTNWsC/02NwQ6CMBBEf4Xs2Zp2LSqe/A/DAegWVkkxLRAN6
 b9b0IPHmbx5s0AgzxTgki3gaebAg0sBdxk0XeVaEmxSBpR4VIhn8ainVvQKCy2s0vJEaGs8aEi
 DpyfLr012A0cjlN8yTPWdmnHVrFjHYRz8e7uc1Qb/7MW/fVZCCa1NQVWVa5PLK/c9u4HDnswEZ
 YzxAx2uFCW+AAAA
X-Change-ID: 20261228-kbug-l1294-f1407e2fb234
To: Ido Schimmel <idosch@nvidia.com>, Petr Machata <petrm@nvidia.com>
Cc: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Jiri Pirko <jiri@resnulli.us>, netdev@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798689554; l=2214;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=GK4qnNGKundg3sSgeS+TPt9vXtPznMFfukcA9YOUIZA=;
 b=k3gKLD4xyUoU0eh7S9mtcnTXqUza/PnvSVYQgI2UtZD8O6bMrRjIE97e8CkQFSff73w6tY/Gz
 BCKLL8pxzuaAqXcGCHw6K3MEhBTeF9KJwn5rocORbQ03A8ENuRkSeXq
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If mlxsw_cmd_map_fa() fails inside the loop, page i is leaked, and the
pages already mapped are freed without UNMAP_FA while the device may
still use them. Free page i as well and call UNMAP_FA before freeing
the pages. According to Ido Schimmel, who tested it, UNMAP_FA is safe
even when MAP_FA was not called.

Found by a static analysis tool.

Fixes: 3e2206da73e3 ("mlxsw: pci: Limit number of entries being sent in single MAP_FA cmd")
Suggested-by: Ido Schimmel <idosch@nvidia.com>
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
Changes in v2:
- Call UNMAP_FA before freeing the pages, as asked by Ido Schimmel;
  subject and message adjusted.
- v1: https://lore.kernel.org/all/20261229-kbug-l1294-v1-1-44d9eaa54d50@illinois.edu/

The fix and the changelog were drafted with AI assistance (Claude Code),
then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/ethernet/mellanox/mlxsw/pci.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/ethernet/mellanox/mlxsw/pci.c | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/drivers/net/ethernet/mellanox/mlxsw/pci.c b/drivers/net/ethernet/mellanox/mlxsw/pci.c
index dc6cad5637d6..e877945af8ee 100644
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
@@ -1747,6 +1749,7 @@ static int mlxsw_pci_fw_area_init(struct mlxsw_pci *mlxsw_pci, char *mbox,
 
 err_cmd_map_fa:
 err_alloc:
+	mlxsw_cmd_unmap_fa(mlxsw_pci->core);
 	for (i--; i >= 0; i--) {
 		mem_item = &mlxsw_pci->fw_area.items[i];
 

---
base-commit: ad79671d21a84fd27629175d1b19eca6758363bb
change-id: 20261228-kbug-l1294-f1407e2fb234

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

