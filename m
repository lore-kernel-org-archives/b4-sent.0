From: James Sawyer <james@jamessawyer.co.uk>
Subject: [PATCH 0/2] drbd: two missing checks on requests from the peer
Date: Fri, 01 Jan 2027 22:19:09 +0000
Message-Id: <20270101-drbd-peer-checks-v1-0-b3f9fec9a6f7@jamessawyer.co.uk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDQAxA0atI1g1kxkWwV5EunJmoqWAlaUtBv
 LvTdvkW/+/gYioO12YHk7e6PtaKcGkgz8M6CWqphkiRKVDAYqngJmKYZ8mLY+RE3I3MLQ1Qs81
 k1M9v2d/+9le6S35+P3AcJ8aV/8V0AAAA
X-Change-ID: 20270101-drbd-peer-checks-27b079f7730a
To: Philipp Reisner <philipp.reisner@linbit.com>, 
 Lars Ellenberg <lars.ellenberg@linbit.com>, 
 =?utf-8?q?Christoph_B=C3=B6hmwalder?= <christoph.boehmwalder@linbit.com>, 
 Jens Axboe <axboe@kernel.dk>
Cc: drbd-dev@lists.linux.dev, linux-block@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798841952; l=1587;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=jpXiJwhtcXn40uotMuxtViKj1+WHySR3I8Ab6sfvoIA=;
 b=KUOi2BBWOhZztUm21QhExFgpu0ohNRK2v7OkTHjVtMII+EYgr3Z0fgKD/qv1qUrK/2q9nyQ41
 4sK16yrUk30ASSlrqCUkUT9DqLF8kUbmhey7fa80KwmlzcWxyzWGrU9
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two requests from the peer are not checked well enough in the in-tree
8.4 driver:

- Patch 1: a request beyond the end of the device reaches the backing
  device and fails there. DRBD then detaches the healthy local disk.
- Patch 2: an online verify request crashes the worker when no
  verify-alg is set, which is the default.

A correct peer sends neither. But while a resource waits for its peer,
any host that can reach the port can act as the peer, unless
cram-hmac-alg is set.

Both bugs were reproduced on arm64 (mainline, KASAN) and x86_64 (Ubuntu
7.0 kernel). With the patches, the connection is dropped and the disk
stays attached. Two patched nodes still resync to identical data.

Not tested: a resync that uses P_RS_DEALLOCATED between two real nodes.

From reading the DRBD 9 rework in for-7.5/drbd, it checks the
P_RS_DEALLOCATED range, but still has the sum that can wrap and still
uses verify_tfm without a check in the sender. I did not run it.

I found these bugs and wrote the patches and this text with an AI
assistant (Claude). I have a reproducer and can send it to you
privately.

---
James Sawyer (2):
      drbd: reject peer requests beyond the end of the device
      drbd: reject an online verify request when no verify-alg is set

 drivers/block/drbd/drbd_receiver.c | 28 ++++++++++++++++++++++++----
 1 file changed, 24 insertions(+), 4 deletions(-)
---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270101-drbd-peer-checks-27b079f7730a

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

