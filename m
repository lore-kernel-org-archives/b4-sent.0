From: James Sawyer <james@jamessawyer.co.uk>
Date: Fri, 01 Jan 2027 22:22:11 +0000
Subject: [PATCH net] afs: fix NULL dereference on a challenge with a
 fileserver service ID
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-afs-challenge-v1-1-c056c7909b8c@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQqDMBREryKzNpAoKPQqpQuNE/1F0pKvUhDv3
 qjLN495O5RJqHgUOxI3UfnEDK4s4KcujjQyZEZlq9Y660wX1GQzzzwlXWBrm6Fm7ZE/38Qgv6v
 3ROSC1z3q2r/pl7OE4/gDOyqXq3YAAAA=
X-Change-ID: 20270101-afs-challenge-e1fe706d3e3c
To: David Howells <dhowells@redhat.com>, 
 Marc Dionne <marc.dionne@auristor.com>
Cc: linux-afs@lists.infradead.org, netdev@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798842135; l=3441;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=qVfRrj5N8nK/qUwKjOLD+VA6IEFY0fzkRfPTj6HyLGo=;
 b=tqvo+RkLH+fMWQwViVIwqIdiTrIONSYrM7eCPiGLuWYmamqb7Dd0U+BHWu2ZPjoQb21eX0ZxH
 MopF68p+BHgAvklI0dU9z/rSsaU2B/r/uEww/MZ47D8YHzTkHIWgUun
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

afs_respond_to_challenge() picks the server record by the service ID in the
CHALLENGE packet. For a fileserver ID it takes the peer's app data as an
afs_server and reads server->cm_rxgk_appdata. But the service ID comes from
the packet, and the peer need not be a fileserver. A volume location server
has no afs_server record, so its app data is NULL.

The first call to a volume location server is a service upgrade probe, and
rxrpc_input_packet_on_conn() accepts a different service ID in the reply to
it. One CHALLENGE for yfs-rxgk with service ID 1 is then enough:

  KASAN: null-ptr-deref in range [0x00000000000000d8-0x00000000000000df]
  Workqueue: afs afs_process_oob_queue
  pc : afs_process_oob_queue+0x1ac/0xf64
  Call trace:
   afs_process_oob_queue+0x1ac/0xf64 (P)
   process_one_work+0x5ec/0xcac
   worker_thread+0x3ac/0xaa0

The worker dies without finishing its work item, so no later challenge is
answered, for any cell or user, until the machine is rebooted.

The packet can come from the volume location server of a cell that the
client uses with a yfs-rxgk key, or from somebody who can see the client's
packet and forge the reply. With a dynamic root mount, an unprivileged user
can add such a key and look up a cell of their own.

If there is no server record, answer the challenge without the callback
token, as is done for a volume location service ID.

Fixes: d98c317fd9aa ("afs: Use rxgk RESPONSE to pass token for callback channel")
Cc: stable@vger.kernel.org
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Tested on mainline 4282ca8931bb (arm64, KASAN) with fake servers; net has
the same code. Without the patch the worker crashed in 5 of 5 runs, three
with the packet from the volume location server and two with a forged one.
Afterwards a correct challenge from another cell, for another user, was not
answered. The same packets with the service ID that the client asked for
did no harm. The crash also happens on Ubuntu's 7.0.0-56.

With the patch there was no crash in 4 attack runs, two of each kind, and
the challenge from the other cell was answered.

Not tested: a real server, or a real fileserver that uses the callback
token.

David's series of August ("rxrpc: Remove OOB challenge/response code")
deletes this function. I found no sign that it was merged, so this is a
small fix for the code as it is now.

I found this bug and wrote the patch and this text with an AI assistant
(Claude), which also ran the tests. I have a reproducer and can send it to
the maintainers off-list.
---
 fs/afs/cm_security.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/fs/afs/cm_security.c b/fs/afs/cm_security.c
index 103168c70dd4d..3542672800f4e 100644
--- a/fs/afs/cm_security.c
+++ b/fs/afs/cm_security.c
@@ -73,6 +73,11 @@ static int afs_respond_to_challenge(struct sk_buff *challenge)
 		case FS_SERVICE:
 		case YFS_FS_SERVICE:
 			server = (struct afs_server *)peer_data;
+			/* The service ID comes from the packet, so the peer
+			 * might not be a fileserver that we know about.
+			 */
+			if (!server)
+				break;
 			if (!server->cm_rxgk_appdata.data) {
 				mutex_lock(&server->cm_token_lock);
 				if (!server->cm_rxgk_appdata.data)

---
base-commit: a3aa9c4fb37098bc972a552399045aedb911300c
change-id: 20270101-afs-challenge-e1fe706d3e3c

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

