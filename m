From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Mon, 07 Dec 2026 01:02:12 -0600
Subject: [PATCH] smb: client: use the primary server's netns for secondary
 channels
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-kbug-l1982-v1-1-146737074688@gmail.com>
X-B4-Tracking: v=1; b=H4sIAPNZFmsC/yXMyw5AMBBA0V+RWWuiI63Hr4iFx5RBkBaRiH9XL
 M/i3gscWSYHeXCBpYMdL7OHDANo+mruSHDrDRihlhhpMdZ7JyaZpShiLY0hVFplCfhgtWT4/GZ
 F+dvt9UDN9h7gvh8EGw4cbgAAAA==
X-Change-ID: 20261206-kbug-l1982-361ffe256597
To: Paulo Alcantara <pc@manguebit.org>, Namjae Jeon <linkinjeon@kernel.org>
Cc: Ronnie Sahlberg <ronniesahlberg@gmail.com>, 
 Shyam Prasad N <sprasad@microsoft.com>, Tom Talpey <tom@talpey.com>, 
 Bharath SM <bharathsm@microsoft.com>, Steve French <stfrench@microsoft.com>, 
 Henrique Carvalho <henrique.carvalho@suse.com>, linux-cifs@vger.kernel.org, 
 samba-technical@lists.samba.org, stable@vger.kernel.org, 
 Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796626931; l=2648;
 i=anhnh.4work@gmail.com; s=20261127; h=from:subject:message-id;
 bh=oDc5reScJinHlXBiHTbye8bI3x0wd+GnD5r/eOE60ls=;
 b=1Zv6TXt/q9UWTFyD1bFa3Qlr9c9bTPJC/w/sF2IV62xab3TBuDAZI7YBOE85b2TmjHxTCf75x
 o4LMAty2mTxAavJE4GHsCMnJrhx2fFpi8+3rpIIYe+FpYHOpNGJdE3s
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=9NJ/0SKqaFZmt1/I5XY11TZSNY2ys6RWB3gvqzrLHmI=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261127 with auth_id=1662
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

cifs_get_tcp_session() takes the network namespace of a new connection
from current, even when it adds a channel to an existing session.
Channels are added from a cifsiod_wq worker at mount time, from
smb2_reconnect() and from smb3_reconfigure(). So the extra channels of
a multichannel mount made in a non-init netns fail to open:

  CIFS: VFS: failed to open extra channel on iface:10.9.2.1 rc=-101

or connect from the initial netns when it can reach the address.

Use the namespace of the primary server when there is one.

Found by a static analysis tool.

Fixes: 705fc522fe9d ("cifs: handle when server starts supporting multichannel")
Fixes: 556bb341f9f2 ("smb: client: introduce multichannel async work during mount")
Cc: stable@vger.kernel.org
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
Tested in QEMU on cifs-next 0fbf78feb38a (x86_64 defconfig + CIFS +
VETH). Samba 4.19.5 runs in one netns with two interfaces. mount.cifs
with vers=3.1.1,multichannel,max_channels=2 runs from a second netns
linked by two veth pairs. The initial netns has no route to the server.

Before: one channel and "failed to open extra channel ... rc=-101" at
mount, after an smbd restart and after a remount from the initial
netns. With a route in the initial netns, the extra channel connects
from there.

After: two channels in all three cases, with both sockets in the
mount's netns. A mount from the initial netns still gets two channels.

Same result with rdma (rxe, ksmbd as server), and on v6.18 for a
channel added on reconnect.

This patch was drafted with AI assistance (Claude, claude-fable-5-2).

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): fs/smb/client/connect.o;
  no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 fs/smb/client/connect.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/fs/smb/client/connect.c b/fs/smb/client/connect.c
index 064b70bf1fdf..b56b9022d120 100644
--- a/fs/smb/client/connect.c
+++ b/fs/smb/client/connect.c
@@ -1820,7 +1820,9 @@ cifs_get_tcp_session(struct smb3_fs_context *ctx,
 
 	tcp_ses->ops = ctx->ops;
 	tcp_ses->vals = ctx->vals;
-	cifs_set_net_ns(tcp_ses, get_net(current->nsproxy->net_ns));
+	cifs_set_net_ns(tcp_ses, get_net(primary_server ?
+					 cifs_net_ns(primary_server) :
+					 current->nsproxy->net_ns));
 
 	tcp_ses->sign = ctx->sign;
 	tcp_ses->conn_id = atomic_inc_return(&tcpSesNextId);

---
base-commit: 0fbf78feb38a18c9eb49f67ad3d3095d11c46295
change-id: 20261206-kbug-l1982-361ffe256597

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

