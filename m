From: David Crawshaw <david@exe.dev>
Subject: [PATCH v2 0/3] fuse: fix data loss when writeback races a
 write-through extending write
Date: Thu, 10 Dec 2026 06:21:09 +0000
Message-Id: <20261210-b4-fuse-wt-eof-v2-0-9d4e15c43dae@exe.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIANVEGmsC/3WNQQ6CMBQFr0L+2m9opUVdeQ/DgtJXqQswLVQM4
 e4Crl1OMm/eTBHBI9I1mykg+ej7bgV5yKhp6+4B9nZlkrnUQsiSTcFujOD3wOgdl6YUhb6c1cm
 A1tErwPlpD96rH8fRPNEMW2UzWh+HPnz2xyQ27288Cc4ZuVKQtdNK2hsmHC0SVcuyfAH7w1xav
 AAAAA==
X-Change-ID: 20261127-b4-fuse-wt-eof-7b71469853be
To: Miklos Szeredi <miklos@szeredi.hu>, 
 "Darrick J. Wong" <djwong@kernel.org>, 
 Christian Brauner <brauner@kernel.org>, 
 Joanne Koong <joannelkoong@gmail.com>, Shuah Khan <shuah@kernel.org>
Cc: fuse-devel@lists.linux.dev, linux-kselftest@vger.kernel.org, 
 linux-fsdevel@vger.kernel.org, regressions@lists.linux.dev, 
 Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>, 
 David Crawshaw <david@exe.dev>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796883676; l=3305;
 i=david@exe.dev; s=20261127; h=from:subject:message-id;
 bh=8EPyyZFr3Ef2QoykIEFSIUrosY2HwaOsFWmER+d4LnE=;
 b=vWcAo8fIqtejaCHdTPTVDOxHJcyVoL3KFBIs/FrI4FwBXu85l6sdFm0lJrSu8k2ui0mDWtbHR
 BD0rl+cKvrsAsk085kWJzS2TwtKVWShdUQwWK/hxwLsTW7wXG+9NYy9
X-Developer-Key: i=david@exe.dev; a=ed25519;
 pk=eQfKiR9S2peqiHuuNGCAaWlxwP+RerhKT2wVxakCrjQ=
X-Endpoint-Received: by B4 Relay for david@exe.dev/20261127 with auth_id=1661
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since v6.17 commit ef7e7cbb323f "fuse: use iomap for writeback",
a write-through pwrite() that extends a file inside the folio
holding EOF can return success and lose its data. This happens
when that folio is dirty and writeback of it starts while the
FUSE_WRITE is in flight.

The mechanism is that fuse_perform_write() unlocks the folio before
sending the request and only updates i_size after the reply, and
iomap_writeback_handle_eof() zeroes the folio beyond the old i_size.

Patch 1 keeps a folio that straddles i_size locked over the request
when the write extends the file within it, and updates i_size before
the folios are unlocked, like iomap_write_iter() does.  Such a folio
is always the only folio of its request.

Patch 2 adds a deterministic selftest case for the data loss, and
patch 3 one for the deadlock v1 had with multi-page writes.

Reproduced on v6.17 and v7.4-rc4+ (9437ee8b6cf9); not on v6.16.

Data lost in the reproducer:

                                   unpatched        patched
  WRITE delayed 200us/0/2ms        1428/1500        0/6000
  8 mounts in parallel             3229/4000        0/4000
  EOF in a large folio (THP)        811/900         0/900
  selftest case (patch 2)          50/50 fail      50/50 pass

The multi-page write beside writeback (patch 3, and a go-fuse
version of it for 30 s at three WRITE delays) deadlocked v1 within
seconds and runs to the end with v2, 0 data lost; it also passes on a
lockdep/KASAN build.  fsx with mmap on, and the 48 generic mmap and
buffered-write fstests that run on a go-fuse loopback, show no change.

(All testing done on x86_64 KVM guests.)

Changes in v2:
- v1 kept the EOF folio locked at any position in a multi-folio
  (big_writes) request, so fuse_send_write_pages() waited for the
  writeback of the earlier folios with it held, while writeback,
  which locks folios in order and sends a batch only once it has the
  next folio, waited for its lock.  Found by sashiko and confirmed by
  Eric Yun Lin Chiang on x86_64 and ARM32.  Now a request stops before
  such a folio when it already holds some, so the folio starts the
  next request and is its only folio.
- New selftest case for that shape (patch 3), with the test server
  advertising FUSE_BIG_WRITES.
- Link to v1: https://lore.kernel.org/r/20261127-b4-fuse-wt-eof-v1-0-e055e2af652d@exe.dev

Disclosure: the bisection and the patches were produced by an AI
coding agent (exe.dev's Shelley, using the Opus 5.5 model).
I reviewed the work and wrote the bulk of the prose.

#regzbot introduced: ef7e7cbb323f

Signed-off-by: David Crawshaw <david@exe.dev>
---
David Crawshaw (3):
      fuse: update i_size before unlocking the EOF folio in write-through writes
      selftests/fuse: test a write extending the file beside writeback of the EOF page
      selftests/fuse: test a multi-page write extending the file beside writeback

 fs/fuse/file.c                                     |  37 ++++-
 .../filesystems/fuse/write_extend_eof_test.c       | 177 ++++++++++++++++++++-
 2 files changed, 212 insertions(+), 2 deletions(-)
---
base-commit: 9437ee8b6cf607e883b36e44bd755968daaebd48
change-id: 20261127-b4-fuse-wt-eof-7b71469853be

Best regards,
--  
David Crawshaw <david@exe.dev>

