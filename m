From: Vincent Jardin <vjardin@free.fr>
Date: Wed, 02 Dec 2026 15:16:33 +0100
Subject: [PATCH net-next v3 2/5] netlink: specs: rt-link: add the lisp link
 type
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-for-upstream-lisp-v1-v3-2-5106ead913fd@free.fr>
References: <20261202-for-upstream-lisp-v1-v3-0-5106ead913fd@free.fr>
In-Reply-To: <20261202-for-upstream-lisp-v1-v3-0-5106ead913fd@free.fr>
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Vincent Jardin <vjardin@free.fr>, Donald Hunter <donald.hunter@gmail.com>, 
 Nicolas Dichtel <nicolas.dichtel@6wind.com>, 
 Simon Horman <horms@kernel.org>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, Shuah Khan <shuah@kernel.org>
Cc: linux-kernel@vger.kernel.org, netdev@vger.kernel.org, 
 linux-doc@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 =?utf-8?q?Asbj=C3=B8rn_Sloth_T=C3=B8nnesen?= <ast@fiberby.net>, 
 Danielle Ratson <danieller@nvidia.com>, 
 Willem de Bruijn <willemb@google.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796220996; l=2099;
 i=vjardin@free.fr; s=20260525; h=from:subject:message-id;
 bh=SDDsxd8z8UySBzOTD9/YyhVjXC5S+nLVL1HlWM+q0xI=;
 b=qjFie0DRWbGhHJV8fAMVWOQcPxkj0pR2w9PTvZfTyAWXFn8KLGYGalNw40O708RZt8omZan41
 BdZs72dI0ljAVzXSmzDlcAyJJR2BnpybzsgIY/4ViotDrPXfjD41VxE
X-Developer-Key: i=vjardin@free.fr; a=ed25519;
 pk=hppgLeFpGpKOi7LNwGEZ4jOYofJCoGd4Jf1ltAabiLw=
X-Endpoint-Received: by B4 Relay for vjardin@free.fr/20260525 with auth_id=871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the attributes of the LISP devices.

Signed-off-by: Vincent Jardin <vjardin@free.fr>
---
 Documentation/netlink/specs/rt-link.yaml | 41 ++++++++++++++++++++++++++++++++
 1 file changed, 41 insertions(+)

diff --git a/Documentation/netlink/specs/rt-link.yaml b/Documentation/netlink/specs/rt-link.yaml
index 81b58633911d..0db51fa49543 100644
--- a/Documentation/netlink/specs/rt-link.yaml
+++ b/Documentation/netlink/specs/rt-link.yaml
@@ -2368,6 +2368,44 @@ attribute-sets:
         name: mode
         type: u8
         enum: ovpn-mode
+  -
+    name: linkinfo-lisp-attrs
+    name-prefix: ifla-lisp-
+    attributes:
+      -
+        name: id
+        type: u32
+        checks:
+          max: 16777215
+        doc: |
+          Instance ID of the packets that the device sends and receives,
+          24 bits. Either this attribute or collect-metadata is required,
+          not both.
+      -
+        name: collect-metadata
+        type: flag
+        doc: |
+          The device takes the instance ID of the packets that it sends
+          from their tunnel metadata. It receives the instance IDs that
+          have no device, and provides the instance ID as tunnel metadata.
+          Either this attribute or id is required, not both.
+      -
+        name: local
+        type: u32
+        byte-order: big-endian
+        display-hint: ipv4
+        doc: |
+          Source address of the packets sent to an IPv4 RLOC, when the
+          tunnel metadata do not give it.
+      -
+        name: local6
+        type: binary
+        display-hint: ipv6
+        checks:
+          exact-len: 16
+        doc: |
+          Source address of the packets sent to an IPv6 RLOC, when the
+          tunnel metadata do not give it.
 
 sub-messages:
   -
@@ -2427,6 +2465,9 @@ sub-messages:
       -
         value: ovpn
         attribute-set: linkinfo-ovpn-attrs
+      -
+        value: lisp
+        attribute-set: linkinfo-lisp-attrs
   -
     name: linkinfo-member-data-msg
     formats:

-- 
2.43.0

