From: Weidong Wang <weidongw@illinois.edu>
Date: Fri, 11 Dec 2026 20:58:27 -0600
Subject: [PATCH rdma-next] RDMA/core: Use the checked ndev in
 rdma_read_gid_l2_fields()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-kbug-l2629-v1-1-4db4ef27a31c@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAFK4HGsC/yWMyw6CMBAAf4Xs2U3alTSUXzEe+lhxUappwZAQ/
 p2qx8lkZoPCWbhA32yQ+SNFXqmCPjUQ7i4NjBIrAykymrTCh18GfJIhi+FsLXfOR9MqqME7803
 W3+wCOU4OE68zXP+qLH7kMH9nsO8HOXnub3kAAAA=
X-Change-ID: 20261210-kbug-l2629-c399e8abd640
To: Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>
Cc: linux-rdma@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797044306; l=1716;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=bwclRSDr7MDzLYZZ1ix9NuXpdhpKOPO1BB5Trq9wdf0=;
 b=msBuPmiAU1qGdBlV3CWInspdm6QPnq1WAPRnOSlXUVtt2qhq8ILEZDvKZUjSx5Q4rEcUaf2x0
 QZOj7M6nbrpDoSOH2tzJUF7TTobVPaISk6rjcZ/oOY/h9RQTWqsTGfl
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rdma_read_gid_l2_fields() checks the result of
rcu_dereference(attr->ndev) for NULL, but then reads attr->ndev a second
time for netdev_walk_all_lower_dev_rcu(). del_gid() clears attr->ndev
while the GID attribute is still referenced, so the second read can
return NULL and the lower device walk oopses on dev->adj_list.

Pass the already checked ndev instead.

Found by a static analysis tool.

Fixes: 943bd984b108 ("RDMA/core: Allow detaching gid attribute netdevice for RoCE")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/infiniband/core/cache.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/infiniband/core/cache.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/infiniband/core/cache.c b/drivers/infiniband/core/cache.c
index 4e376a866715..972553ef5554 100644
--- a/drivers/infiniband/core/cache.c
+++ b/drivers/infiniband/core/cache.c
@@ -1382,8 +1382,8 @@ int rdma_read_gid_l2_fields(const struct ib_gid_attr *attr,
 			 * device is vlan device, consider vlan id of
 			 * the lower vlan device for this gid entry.
 			 */
-			netdev_walk_all_lower_dev_rcu(attr->ndev,
-					get_lower_dev_vlan, &priv);
+			netdev_walk_all_lower_dev_rcu(ndev, get_lower_dev_vlan,
+						      &priv);
 		}
 	}
 	rcu_read_unlock();

---
base-commit: 2813277c2da4f8fd3d25520aa4d6191512b21f72
change-id: 20261210-kbug-l2629-c399e8abd640

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

