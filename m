From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Subject: [PATCH v2 0/5] regmap: Fix the cache after failed raw writes
Date: Thu, 24 Dec 2026 18:05:56 +0200
Message-Id: <20261224-regmap-drop-failed-write-v2-0-aa7db536fabd@ahmedabdelfattah.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NQQ6CMBBFr0K6dgxUadWV9zAshnagYxBIW6uGc
 HcBL+DyJe+/P4lAnimISzYJT4kDD/0CcpcJ47BvCdguLGQuVSGlBE/tA0ewfhihQe7IwstzJLD
 lQZVa67IujFjmo6eG31v6Vv04POs7mbj2VsNxiIP/bN+pWL0/blIBOWjM9UkaZY/qfEX3IIu1p
 a7BGNHtLSVRzfP8BXv/4qfdAAAA
X-Change-ID: 20261222-regmap-drop-failed-write-d53657775b1c
To: Mark Brown <broonie@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>
Cc: Johan Hovold <johan@kernel.org>, driver-core@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798128370; l=3161;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=a/JHsxRT1hBxn5HuP2btBlSWeUxZUIkCcNoraVlhAO8=;
 b=HmzWaWmVwL95/R8IxZykgubCpVuTLKX6nTN7QRH7IDpvb3uFv58ti85EG1O1Q6wVcDAhRQRqv
 IWHMoVWvV3TD4wf3mqlLXeVQGwHf0mMIgjgBQHf0tcHIwJW1evyUHlU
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

Patch 3 fixes the range, patch 4 the error paths that did not drop
anything. Patches 1 and 2 fix two older bugs in the same code that came
up in the review of v1: allocations with GFP_KERNEL under a spinlock,
and noinc writes that are split at the end of a window. Patch 5 adds KUnit
tests.

The new tests fail without the fixes and pass with them. The exception is
patch 1: without it the tests pass, but the kernel log has a "sleeping
function called from invalid context". All regmap KUnit tests pass on UML,
and on x86_64 with KASAN, lockdep and DEBUG_ATOMIC_SLEEP, with no warnings
in the kernel log. The error paths of asynchronous writes in patch 4 are
not covered by a test.

Asynchronous writes that are scheduled but fail later have the same
problem and are not changed here.

---
Changes in v2:
- New patch 1: do not allocate with GFP_KERNEL while a fast_io map holds its
  spinlock. The new raw_write_error test triggered this with
  REGCACHE_FLAT_S. My test run for v1 had logged the warning too, but I only
  looked at the test results (Sashiko, Mark)
- New patch 2: do not split noinc writes at the end of a window (Sashiko)
- Patch 4: also drop the registers if an asynchronous write cannot be
  scheduled, and correct the commit message about asynchronous writes
  (Sashiko)
- Patch 5: add a test for noinc writes in a window
- Link to v1: https://patch.msgid.link/20261222-regmap-drop-failed-write-v1-0-7a0782c6d469@ahmedabdelfattah.dev

---
Ahmed Abdelfattah (5):
      regmap: Use the map's allocation flags when writing registers
      regmap: Do not split noinc writes at the end of a window
      regmap: Drop the right registers when a raw write fails
      regmap: Drop failed raw writes from the cache on all error paths
      regmap: kunit: Test the cache after failed raw writes

 drivers/base/regmap/internal.h       |   5 +
 drivers/base/regmap/regmap-kunit.c   | 206 +++++++++++++++++++++++++++++++++++
 drivers/base/regmap/regmap-raw-ram.c |  25 ++++-
 drivers/base/regmap/regmap.c         |  72 ++++++++----
 4 files changed, 283 insertions(+), 25 deletions(-)
---
base-commit: 91c93871bc4f958ad8b2d930d70d08c2fcc5c920
change-id: 20261222-regmap-drop-failed-write-d53657775b1c

Best regards,
--  
Ahmed Abdelfattah <me@ahmedabdelfattah.dev>

