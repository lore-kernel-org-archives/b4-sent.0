From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Subject: [PATCH 0/3] regmap: Fix the cache after failed raw writes
Date: Tue, 22 Dec 2026 16:10:40 +0200
Message-Id: <20261222-regmap-drop-failed-write-v1-0-7a0782c6d469@ahmedabdelfattah.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqDMBBA4avIrDvQTImBXkW6iMmoU6qGif0B8
 e6NuvwW762QWYUz3KsVlD+SZZ4KzKWCMPipZ5RYDHSl2hARKvejTxh1Tth5eXHEr8rCGO2tts4
 525oAJU/KnfyOdfM4nd/tk8Oy/2Db/uQDMVR8AAAA
X-Change-ID: 20261222-regmap-drop-failed-write-d53657775b1c
To: Mark Brown <broonie@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>
Cc: Johan Hovold <johan@kernel.org>, driver-core@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797948649; l=1872;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=U5ZNaflA7iunkpa7gl78DCCVIH9VzDp4vGIaztCLr/Y=;
 b=1ZQUlfCnK0VPzW0UY6c7yFKWqOveByrUEzmG7JKFDX6oLlwTKJizryO0D0a9g+2wCzga7/jB9
 XSr5m6F3SdHC6eWCiF09N5MDYEAFAjUoZPF4yS4Ty+urCv5Yqq9kUQL
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a raw write to the device fails, regmap drops the registers from the
cache, so that the next read asks the device. It drops the wrong ones, and
on some error paths none at all. The cache then holds values that the
device never got, and a good value of a neighbouring register can get
lost.

I found this with a small module that lets the bus write fail. This is
the cache of registers 0 to 7 with a maple cache on 6.18, after a failed
write of register 2 (it held 12) and then a failed bulk write of a2 to a5
to registers 2 to 5 (-- is not cached):

                              0  1  2  3  4  5  6  7
  before                     10 11 12 13 14 15 16 17
  write fails                10 11 -- -- 14 15 16 17
  bulk write fails           10 11 -- -- a4 a5 16 17
  same, without gather       10 11 a2 a3 a4 a5 16 17

Patch 1 fixes the range, patch 2 the error paths that did not drop
anything, and patch 3 adds KUnit tests for both.

The new tests fail without the fixes and pass with them. All regmap KUnit
tests pass on UML, and on x86_64 with KASAN and lockdep.

Asynchronous writes have the same problem and are not changed here.

---
Ahmed Abdelfattah (3):
      regmap: Drop the right registers when a raw write fails
      regmap: Drop failed raw writes from the cache on all error paths
      regmap: kunit: Test the cache after failed raw writes

 drivers/base/regmap/internal.h       |   5 ++
 drivers/base/regmap/regmap-kunit.c   | 134 +++++++++++++++++++++++++++++++++++
 drivers/base/regmap/regmap-raw-ram.c |  25 +++++--
 drivers/base/regmap/regmap.c         |  47 +++++++++---
 4 files changed, 195 insertions(+), 16 deletions(-)
---
base-commit: 91c93871bc4f958ad8b2d930d70d08c2fcc5c920
change-id: 20261222-regmap-drop-failed-write-d53657775b1c

Best regards,
--  
Ahmed Abdelfattah <me@ahmedabdelfattah.dev>

