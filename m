From: James Sawyer <james@jamessawyer.co.uk>
Date: Fri, 01 Jan 2027 22:19:10 +0000
Subject: [PATCH 1/2] drbd: reject peer requests beyond the end of the
 device
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-drbd-peer-checks-v1-1-b3f9fec9a6f7@jamessawyer.co.uk>
References: <20270101-drbd-peer-checks-v1-0-b3f9fec9a6f7@jamessawyer.co.uk>
In-Reply-To: <20270101-drbd-peer-checks-v1-0-b3f9fec9a6f7@jamessawyer.co.uk>
To: Philipp Reisner <philipp.reisner@linbit.com>, 
 Lars Ellenberg <lars.ellenberg@linbit.com>, 
 =?utf-8?q?Christoph_B=C3=B6hmwalder?= <christoph.boehmwalder@linbit.com>, 
 Jens Axboe <axboe@kernel.dk>
Cc: drbd-dev@lists.linux.dev, linux-block@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798841952; l=3915;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=dTssznYgkAjZapS+c3lPm/VvyP3SLR2cjybuQYkDzIY=;
 b=VRv5nTw1XSbgVgFzVEfKsQxx3TZIYibqezYtjIjxYmD+55gQf6hjvYFvGru59yJ1TXW1k5jy7
 Qergu61ibqVCNekmle58KCSwRsmeQj1q3B00iDQQ0DtVY3CzNmnnRXy
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

receive_rs_deallocated() submits the range it gets from the peer without
checking it against the size of the device. receive_DataRequest() and
read_in_block() do check, but the sum "sector + (size >> 9)" wraps for a
sector close to the end of the 64 bit range.

The backing device then fails the request. DRBD takes that for a failing
local disk and, with the default on-io-error policy, detaches it. On a
primary without a connected peer, all further I/O fails.

Add a range check that cannot wrap and use it in all three places. Also
check the size in receive_rs_deallocated(), as the other two do.

Tested on arm64 with KASAN and on x86_64 with v7.0: a request beyond the
end now only drops the connection. On arm64, two nodes still resync to
identical data.

Fixes: b411b3637fa7 ("The DRBD driver")
Fixes: 700ca8c04a0f ("drbd: Implement handling of thinly provisioned storage on resync target nodes")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 drivers/block/drbd/drbd_receiver.c | 23 +++++++++++++++++++----
 1 file changed, 19 insertions(+), 4 deletions(-)

diff --git a/drivers/block/drbd/drbd_receiver.c b/drivers/block/drbd/drbd_receiver.c
index 4869434dc73a7..57ff22a3f1b79 100644
--- a/drivers/block/drbd/drbd_receiver.c
+++ b/drivers/block/drbd/drbd_receiver.c
@@ -1641,6 +1641,15 @@ static void drbd_csum_ee_size(struct crypto_shash *h,
 	r->i.size = tmp;
 }
 
+/* Written so that a sector close to the end of the u64 range cannot wrap. */
+static bool peer_range_valid(struct drbd_device *device, sector_t sector,
+			     unsigned int size)
+{
+	const sector_t capacity = get_capacity(device->vdisk);
+
+	return sector <= capacity && (size >> 9) <= capacity - sector;
+}
+
 /* used from receive_RSDataReply (recv_resync_read)
  * and from receive_Data.
  * data_size: actual payload ("data in")
@@ -1701,7 +1710,7 @@ read_in_block(struct drbd_peer_device *peer_device, u64 id, sector_t sector,
 
 	/* even though we trust out peer,
 	 * we sometimes have to double check. */
-	if (sector + (ds>>9) > capacity) {
+	if (!peer_range_valid(device, sector, ds)) {
 		drbd_err(device, "request from peer beyond end of local disk: "
 			"capacity: %llus < sector: %llus + size: %u\n",
 			(unsigned long long)capacity,
@@ -2627,7 +2636,6 @@ static int receive_DataRequest(struct drbd_connection *connection, struct packet
 	struct drbd_peer_device *peer_device;
 	struct drbd_device *device;
 	sector_t sector;
-	sector_t capacity;
 	struct drbd_peer_request *peer_req;
 	struct digest_info *di = NULL;
 	int size, verb;
@@ -2637,7 +2645,6 @@ static int receive_DataRequest(struct drbd_connection *connection, struct packet
 	if (!peer_device)
 		return -EIO;
 	device = peer_device->device;
-	capacity = get_capacity(device->vdisk);
 
 	sector = be64_to_cpu(p->sector);
 	size   = be32_to_cpu(p->blksize);
@@ -2647,7 +2654,7 @@ static int receive_DataRequest(struct drbd_connection *connection, struct packet
 				(unsigned long long)sector, size);
 		return -EINVAL;
 	}
-	if (sector + (size>>9) > capacity) {
+	if (!peer_range_valid(device, sector, size)) {
 		drbd_err(device, "%s:%d: sector: %llus, size: %u\n", __FILE__, __LINE__,
 				(unsigned long long)sector, size);
 		return -EINVAL;
@@ -4799,6 +4806,14 @@ static int receive_rs_deallocated(struct drbd_connection *connection, struct pac
 	sector = be64_to_cpu(p->sector);
 	size = be32_to_cpu(p->blksize);
 
+	if (size <= 0 || !IS_ALIGNED(size, 512) ||
+	    size > (DRBD_MAX_BBIO_SECTORS << 9) ||
+	    !peer_range_valid(device, sector, size)) {
+		drbd_err(device, "invalid deallocated range from peer: sector: %llus, size: %u\n",
+			 (unsigned long long)sector, size);
+		return -EINVAL;
+	}
+
 	dec_rs_pending(peer_device);
 
 	if (get_ldev(device)) {

-- 
2.98.0

