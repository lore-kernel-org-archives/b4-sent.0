From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Tue, 29 Dec 2026 16:39:25 +0800
Subject: [PATCH net] net: eql: look up the slave in the netns of the master
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-eql-slave-netns-v1-1-bffd2d1b47f5@gmail.com>
X-B4-Tracking: v=1; b=H4sIALxxM2sC/12MwQrCMBBEf6Xs2QUbtVB/RTxs4sRGyqrZWoTSf
 zfRm8eZefMWMuQEo2OzUMacLN21hHbTUBhEr+B0KZnc1nWtcz3jObKNMoMVkxpH8V3cx152OFB
 5PTJien+NJyoInX+lvfwNYaquinkxsM+iYajVv7XOtK4fqfgwG58AAAA=
X-Change-ID: 20261229-eql-slave-netns-fab6f4f9a3e5
To: Andrew Lunn <andrew+netdev@lunn.ch>, Paolo Abeni <pabeni@redhat.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>
Cc: "Eric W. Biederman" <ebiederm@xmission.com>, netdev@vger.kernel.org, 
 Maoyi Xie <maoyixie.tju@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798533564; l=2729;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=7GYUCN5DzcKCtCOyoDkTEUyF5FT6MdoD5JE4DmaxYlk=;
 b=a05itoBXbi7K5tHwDO9iFHuXYqvczbs+VuuHII6ypRlKkqTehcCKiWSyeJYeTad+hcMf50Qs6
 YONQke51O3tDwsT5jD9lOP+/V4LBRa+f9gNxPH9BbbIeDIg80tJPZxt
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The eql ioctls look up the slave by name in init_net, even when eql is in
another netns. A container that owns eql does not find its own devices.
EQL_GETSLAVECFG needs no capability and shows which device names exist on
the host. The other three need CAP_NET_ADMIN in the initial user namespace
and act on the device of the host with that name.

Use the netns of the eql device.

Commit 680451326592 ("ieee802154: look up the wpan_phy dump ifindex in the
caller's netns") fixed the same kind of lookup.

Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in QEMU on an unmodified kernel, with eql in another netns. The
fix was tested with the same reproducer.

Fixes: 881d966b48b0 ("[NET]: Make the device list and device lookups per namespace.")
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the reproducer and this patch.
---
 drivers/net/eql.c | 8 ++++----
 1 file changed, 4 insertions(+), 4 deletions(-)

diff --git a/drivers/net/eql.c b/drivers/net/eql.c
index 06083b9841ba..ab87ac1afd46 100644
--- a/drivers/net/eql.c
+++ b/drivers/net/eql.c
@@ -418,7 +418,7 @@ static int eql_enslave(struct net_device *master_dev, slaving_request_t __user *
 	if (copy_from_user(&srq, srqp, sizeof (slaving_request_t)))
 		return -EFAULT;
 
-	slave_dev = __dev_get_by_name(&init_net, srq.slave_name);
+	slave_dev = __dev_get_by_name(dev_net(master_dev), srq.slave_name);
 	if (!slave_dev)
 		return -ENODEV;
 
@@ -461,7 +461,7 @@ static int eql_emancipate(struct net_device *master_dev, slaving_request_t __use
 	if (copy_from_user(&srq, srqp, sizeof (slaving_request_t)))
 		return -EFAULT;
 
-	slave_dev = __dev_get_by_name(&init_net, srq.slave_name);
+	slave_dev = __dev_get_by_name(dev_net(master_dev), srq.slave_name);
 	if (!slave_dev)
 		return -ENODEV;
 
@@ -490,7 +490,7 @@ static int eql_g_slave_cfg(struct net_device *dev, slave_config_t __user *scp)
 	if (copy_from_user(&sc, scp, sizeof (slave_config_t)))
 		return -EFAULT;
 
-	slave_dev = __dev_get_by_name(&init_net, sc.slave_name);
+	slave_dev = __dev_get_by_name(dev_net(dev), sc.slave_name);
 	if (!slave_dev)
 		return -ENODEV;
 
@@ -523,7 +523,7 @@ static int eql_s_slave_cfg(struct net_device *dev, slave_config_t __user *scp)
 	if (copy_from_user(&sc, scp, sizeof (slave_config_t)))
 		return -EFAULT;
 
-	slave_dev = __dev_get_by_name(&init_net, sc.slave_name);
+	slave_dev = __dev_get_by_name(dev_net(dev), sc.slave_name);
 	if (!slave_dev)
 		return -ENODEV;
 

---
base-commit: a786e9f71866ac875e994e166e555e1da57042c4
change-id: 20261229-eql-slave-netns-fab6f4f9a3e5

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

