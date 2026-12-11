From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 06:07:31 +0000
Subject: [PATCH 6.1.y 2/2] tipc: Dont send random pad bytes in
 RESET/ACTIVATE messages
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-btrfs-tipc-61b-v1-2-e04d65f24c25@certik.com>
References: <20261211-btrfs-tipc-61b-v1-0-e04d65f24c25@certik.com>
In-Reply-To: <20261211-btrfs-tipc-61b-v1-0-e04d65f24c25@certik.com>
To: stable@vger.kernel.org
Cc: FAN YE <fy15309206903@gmail.com>, David Sterba <dsterba@suse.com>, 
 Qu Wenruo <wqu@suse.com>, linux-btrfs@vger.kernel.org, 
 David Laight <david.laight.linux@gmail.com>, 
 Jakub Kicinski <kuba@kernel.org>, Jon Maloy <jmaloy@redhat.com>, 
 netdev@vger.kernel.org, tipc-discussion@lists.sourceforge.net
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796969249; l=2802;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=q/O8B7P02Evc6wAlEcBaw1twyidjP33poGddxRxsDzw=;
 b=4DS6TKJQmL3W25zF80T0NAEjqH0Zgsd6cYFsuEDKArSOGag1TAyRlmHSZYeUtcNaV1m94lmUt
 FLDEyOcS0KmAlyGuOfzoXCrBebsQixHA2IfXgjN4q81tZq3MeJ2TI4x
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: David Laight <david.laight.linux@gmail.com>

commit 81c600c26302a27852ed8b19c5f2f647ea3555c9 upstream.

The interface name is passed in a fixed length (TIPC_MAX_IF_NAME) buffer.
Replace the strcpy(data, l->if_name) with memcpy() so that the
pad bytes are actually written (l->if_name[] is zero padded)
rather than sending random bytes from the skb to the remote system.

Replace two other strcpy() with strscpy().

Fixes: e74a386d70c7 ("tipc: remove pre-allocated message header in link struct")
Signed-off-by: David Laight <david.laight.linux@gmail.com>
Reviewed-by: Tung Nguyen <tung.quang.nguyen@est.tech>
Link: https://patch.msgid.link/20260829115813.188600-1-david.laight.linux@gmail.com
Signed-off-by: Jakub Kicinski <kuba@kernel.org>
[ adapted to 6.1.y: strscpy() requires an explicit size ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.1.y has only the three-argument strscpy(), so the two converted
calls pass sizeof() of the destination. The memcpy() change that
stops the random pad bytes is the upstream one.

Tested on v6.1.194:
- x86_64 allmodconfig W=1 build of net/tipc/link.o, base vs patched,
  no new warnings
- booted base and patched kernels under QEMU/KVM with TIPC set up in
  single-node mode. A two-node exchange was not run, so the frame
  contents were checked in the source only.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

 net/tipc/link.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/net/tipc/link.c b/net/tipc/link.c
index 6c6d8546c578..9bdb054eafaa 100644
--- a/net/tipc/link.c
+++ b/net/tipc/link.c
@@ -528,7 +528,7 @@ bool tipc_link_create(struct net *net, char *if_name, int bearer_id,
 	snprintf(l->name, sizeof(l->name), "%s:%s-%s:unknown",
 		 self_str, if_name, peer_str);
 
-	strcpy(l->if_name, if_name);
+	strscpy(l->if_name, if_name, sizeof(l->if_name));
 	l->addr = peer;
 	l->peer_caps = peer_caps;
 	l->net = net;
@@ -599,7 +599,7 @@ bool tipc_link_bc_create(struct net *net, u32 ownnode, u32 peer, u8 *peer_id,
 		snprintf(l->name, sizeof(l->name), "%s:%s", tipc_bclink_name,
 			 peer_str);
 	} else {
-		strcpy(l->name, tipc_bclink_name);
+		strscpy(l->name, tipc_bclink_name, sizeof(l->name));
 	}
 	trace_tipc_link_reset(l, TIPC_DUMP_ALL, "bclink created!");
 	tipc_link_reset(l);
@@ -1923,7 +1923,7 @@ static void tipc_link_build_proto_msg(struct tipc_link *l, int mtyp, bool probe,
 			msg_set_dest_session(hdr, l->peer_session);
 		}
 		msg_set_max_pkt(hdr, l->advertised_mtu);
-		strcpy(data, l->if_name);
+		memcpy(data, l->if_name, TIPC_MAX_IF_NAME);
 		msg_set_size(hdr, INT_H_SIZE + TIPC_MAX_IF_NAME);
 		skb_trim(skb, INT_H_SIZE + TIPC_MAX_IF_NAME);
 	}

-- 
2.43.0

