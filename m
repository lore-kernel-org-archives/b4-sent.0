From: Zachary Stubbs <zachary.sf.stubbs@gmail.com>
Subject: [PATCH 0/3] i2c: algo: bit: Don't report success after an SCL
 timeout
Date: Sun, 27 Dec 2026 06:23:30 -0600
Message-Id: <20261227-b4-i2c-scl-timeout-v1-0-b5f7b2cefbbe@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQrCQAxA4auUrA2YOGjxKuKinUk10j8mUxHK3
 N1pu/wW761gElUM7tUKUb5qOo0FdKrAv5vxJaihGPjMV2K+YetQ2aP5HpMOMi0JL4Ed1R2FmgR
 KOEfp9LdPH8/DtrQf8Wk7Qc5/dWGX7HYAAAA=
X-Change-ID: 20261227-b4-i2c-scl-timeout-3d2418f1d81e
To: Andi Shyti <andi.shyti@kernel.org>, 
 Wolfram Sang <wsa+renesas@sang-engineering.com>
Cc: linux-i2c@vger.kernel.org, Jean Delvare <jdelvare@suse.com>, 
 Stanley Chong <ale.sarick@gmail.com>, 
 Zachary Stubbs <zachary.sf.stubbs@gmail.com>, 
 Karel Kulhavy <clock@twibright.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798374210; l=3869;
 i=zachary.sf.stubbs@gmail.com; s=20261227; h=from:subject:message-id;
 bh=uVRSU947icZWTyVp+QKwFOV/oo7zebX5gmFTVfjWldU=;
 b=b74/M0sxtoDkZ0vfovqPJ2XE4JgWN80DLOj6amWOJFGj/OiQda7Uv+vFf7G8hY6LFOf5Uzib0
 vCiPvylyQdiB9Jww/7DDRze9pvs3pxqrmjuYA2bnTz1u4ln4/JegEkM
X-Developer-Key: i=zachary.sf.stubbs@gmail.com; a=ed25519;
 pk=/xSfLmlnzgmjeZV88qPsX57heg8MrsCJas40kBLKkpU=
X-Endpoint-Received: by B4 Relay for zachary.sf.stubbs@gmail.com/20261227 with auth_id=2009
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

i2c-algo-bit gives up waiting for SCL after adap->timeout, but in two
places it carries on as if SCL had gone high. A target that stretches the
clock for longer then loses step with the driver. The transfer can end in
success although the data is wrong, and the target can store bytes that
nobody asked it to write.

Patch 1 fixes this for the repeated START, patch 2 for the retry of an
address. Patch 3 returns -ETIMEDOUT for a timeout in the address phase
instead of -ENXIO; the first two work without it.

Parts of this were seen before. Kyösti Mälkki noted in 2002 that the
return code of sclhi() is ignored in several places [1]. Karel Kulhavy
sent a patch for both places in 2005, because the retries delayed his
boot [2]. It was never merged. I found no report of wrong data, though.

Tested on a Raspberry Pi 5 with i2c-gpio, a timeout of 100 ms and Linux
6.12.119. The target is an FPGA that acts as a small EEPROM and can stretch
the clock after any bit, for any time. Every kernel got the same 3000
random reads of 4 bytes, each with one stretch, and an ordinary read after
each of them. The test compares what the driver returned with what the
EEPROM holds, and counts the reads that ended in success although data was
wrong or a byte in the EEPROM had changed:

                                     the read    the ordinary read
                                                 after it
  6.12.119                              19              23
  + this series                          0              29
  + check for a free bus                19               0
  + this series and that check           0               0

In 2000 random sequences of up to three transfers, there were 44 such
transfers with 6.12.119, 23 with this series, and none with the check on
top.

The check is one of SCL and SDA before the first START of a transfer, like
the one Stanley Chong is working on [3]. So neither replaces the other. The
series alone makes the second column a bit worse, because it reports an
error in cases where the target still holds SDA.

The price of patch 2: 54 of the 3000 reads worked before and now fail with
-ETIMEDOUT. In all of them the target stretched for more than 200 ms within
an address byte, which the old code survived because it kept retrying for
up to 800 ms.

One result may matter for the check. After an error the target can still
hold SDA, in the middle of a byte. Today the clocks of the next transfers
free it. With the check alone nobody clocks SCL any more: in a simulation
of this driver, 110 of the 3000 reads left the bus in a state where each of
the next six transfers failed with -EAGAIN. With this series and up to nine
clocks before the check gives up, no read ended in success with wrong data,
and the next read always worked, after all 3000 reads and 2000 sequences on
the hardware. I have a patch for that if it is of interest.

Mainline is only compiled so far (x86, allmodconfig, W=1). For 6.12.119 the
patches apply with an offset of one line.

[1] https://lore.kernel.org/lm-sensors/Pine.OSF.4.50.0211280002430.20734-100000@kosh.hut.fi/
[2] https://lore.kernel.org/lm-sensors/20050611110823.GA21311@kestrel/
[3] https://lore.kernel.org/linux-i2c/20261027130315.390-1-ale.sarick@gmail.com/

---
Zachary Stubbs (3):
      i2c: algo: bit: Stop if SCL stays low at a repeated START
      i2c: algo: bit: Don't retry an address while a target holds the bus
      i2c: algo: bit: Report an SCL timeout of the address phase as such

 drivers/i2c/algos/i2c-algo-bit.c | 45 +++++++++++++++++++++++++++++++++-------
 1 file changed, 38 insertions(+), 7 deletions(-)
---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261227-b4-i2c-scl-timeout-3d2418f1d81e

Best regards,
--  
Zachary Stubbs <zachary.sf.stubbs@gmail.com>

