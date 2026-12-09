From: Alex Ainscow <aainscow@uk.ibm.com>
Subject: [PATCH 00/25] libceph: EC direct reads, pool migration and EC
 pools over zones
Date: Wed, 09 Dec 2026 13:40:43 +0000
Message-Id: <20261209-libceph-ec-direct-reads-pool-migration-v1-0-855629aab191@uk.ibm.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/0WO2w6CMBBEf6Xps5uUBbn9iuGhLYuuisUWiAnh3
 61g9HGSmTNnkYE8U5C1WKSnmQO7RwzJQUh70Y8zAbcxS1SYJ6hKuLOxNFyALLTsyY7gSbcBBuf
 u0PPZ6zEiQKPFY2HSwmapjLDBU8ev7ejU7DlM5hr3H/q34ek5RYNxr/0FavG9L8BkP4Oo624EG
 xaOhIUhzFSp83rGD9DoQGBd3/NYi7SrVJYgVWVlZbOubyvCxoX5AAAA
X-Change-ID: 20261208-libceph-ec-direct-reads-pool-migration-a2c257b37c43
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Jeff Layton <jlayton@kernel.org>, Kees Cook <kees@kernel.org>, 
 "Gustavo A. R. Silva" <gustavoars@kernel.org>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-hardening@vger.kernel.org, 
 Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796823655; l=18265;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=6Dy6MkiyAVYWBdR8QErO6tu4IcZJn89G03EgFlekrJw=;
 b=B7FkaHaAWW2YL7CiVuGX9OMCK/4NTChFOWuV8JDEsKJXqDfM8KtkcyTmqJw2sIyLEGWO27e7C
 Pth1D7Ak2QOAer37StbO9dTQ5mJbkniK8p1RsIGzX0fv7+R6MLQAhme
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series brings three Ceph server features to libceph, following
what the userspace client (Objecter) does for each:

 - EC direct reads: a read of an optimized erasure-coded pool goes
   straight to the shard that holds the data, and a read of several
   chunks is split across the shards, instead of every read going
   through the primary.
 - Pool migration: a pool can be migrated to another pool while it is
   in use; the client follows the OSDs' redirects and the migration's
   progress, so reads, writes and watches reach the right pool during
   and after the move.
 - Erasure-coded pools over zones: with read_from_replica=localize and
   crush_location, direct reads stay within the client's zone.

The Ceph design documents for these features:

  EC direct reads:
    https://docs.ceph.com/en/latest/dev/osd_internals/erasure_coding/direct_reads/
  Pool migration:
    https://docs.ceph.com/en/latest/dev/pool-migration-design/
  Erasure-coded pools over zones (EC stretch cluster):
    https://docs.ceph.com/en/latest/dev/osd_internals/erasure_coding/ec_stretch_cluster/

The series advertises two feature bits that libceph doesn't today, both
in patch 25: OSD_STRETCH_ZONES (bit 54), which the cluster uses to give
a client these features, and SERVER_OCTOPUS, which bit 54's feature
incarnation requires.  It does not advertise SERVER_PACIFIC through
SERVER_UMBRELLA: patch 6 only defines them, as ceph.git has them, and
nothing in the series uses them.  It does not add CRUSH MSR support
either, which a cluster requires of its clients once it uses an MSR
rule; that comes with the later release bits in a separate series.

The first five patches fix or change mainline behaviour that the
features rely on, and can be taken on their own.

 1: libceph: check for a new interval for a read sent to a replica
    A read sent to a replica is re-sent on a new interval only if its
    acting set changed, but the OSDs drop it on any new interval: a read
    in flight when, for example, min_size changes hangs.  Since v5.8
    (117d96a04f00).
 2: libceph: hold a write while the pool it is sent to is full
    Three of the four checks looked only at the pool a write was made
    for, not the one it is sent to (a cache tier, later a migration
    target): a write to a full tier was sent anyway, and not failed with
    -ENOSPC under abort_on_full.
 3: libceph: treat a change of a pool's peering CRUSH rules as a new interval
    Decodes pg_pool_t up to v31, so that "ceph osd pool stretch set" and
    "unset" are the new interval they are on the OSDs.
 4: libceph: decode a pool's tiering and dedup tier
 5: libceph: read from the primary of a tier, a pool with tiers or a dedup pool
    As Objecter does since ceph commit 52c64257587.  Since v5.8
    (117d96a04f00).

Pool format and primary-first pg_temp (patches 6 to 10).  The
definitions of the feature bits up to SERVER_UMBRELLA, pg_pool_t v32 to
v34, and the order in which the monitors store the pg_temp of an
optimized EC pool.

 6: libceph: define SERVER_OCTOPUS through SERVER_UMBRELLA feature bits
    Definitions only, with the old meanings of bits 31, 50, 52, 53 and
    54 retired.  Of these, only SERVER_OCTOPUS is advertised, by patch
    25.
 7: libceph: decode pg_pool_t v32 and v33
 8: libceph: decode pg_pool_t v34
 9: libceph: undo the primary-first pg_temp order of optimized EC pools
10: libceph: treat enabling EC optimizations on a pool as a new interval

Pool migration (patches 11 to 15).

11: libceph: decode the migration watermark of a redirect reply
12: libceph: follow pool migrations
13: libceph: keep the migration watermarks of redirected requests
14: libceph: show pool migrations in debugfs
15: libceph: move linger requests on a pool migration redirect

EC direct reads (patches 16 to 21).

16: libceph: add GET_INTERNAL_VERSIONS_V2 op and EC direct read flags
17: libceph: let a reply carry data for more than one op
18: ceph: read from the primary when the object version is needed
19: libceph: support for EC direct reads
20: libceph: support one-shot requests to a given shard
21: libceph: split EC direct reads across shards

Zones, older OSDs and the feature bit (patches 22 to 25).

22: libceph: decode pg_pool_t v35
23: libceph: support for EC direct reads in pools over zones
24: libceph: stop attempting EC split reads against pre-V2 OSDs
25: libceph: advertise SERVER_OCTOPUS and OSD_STRETCH_ZONES

How the features work
---------------------

EC direct reads.  With read_from_replica=balance (or localize), a read
within one chunk of an optimized EC pool is sent to the shard that holds
it, flagged CEPH_OSD_FLAG_EC_DIRECT_READ.  If that shard cannot serve
it, the OSD fails it with -EAGAIN and it is sent to the primary, as
replica reads already are.  A read of several chunks is split into one
sub-read per data shard.  Each sub-read also fetches the shard's object
versions with GET_INTERNAL_VERSIONS_V2, and the pieces are put together
only if every shard has a version consistent with the others, so a write
that races the sub-reads is detected.  Otherwise, or if any sub-read
fails, the whole read is sent to the primary.  A split read goes back to
the primary only once all of its sub-reads have answered, as in
Objecter.  A split read that is aborted or times out fails with that
error, as the read sent whole would.  Sparse reads (CephFS under
sparseread, and encrypted files) are split too: each shard's extents are
checked and merged into the request's extent map, and any inconsistency
sends the read to the primary.

No released Ceph version, Umbrella included, gives this client EC direct
reads without further changes on the server or in the client: they need
ceph PR 73794 and GET_INTERNAL_VERSIONS_V2, which are only in main.
Against Umbrella and older OSDs the client reads through the primary, as
it does today.  A later series could fall back on
GET_INTERNAL_VERSIONS_V1 for Umbrella OSDs, but that needs the client to
advertise SERVER_UMBRELLA first.

Against OSDs without GET_INTERNAL_VERSIONS_V2, the first split read
that one of them rejects falls back to the primary, and split reads
stop for the life of the client instance (patch 24), so a new mount or
map tries again after the cluster is upgraded.  Reads of a single chunk
carry no version op and keep working.

Pool migration.  libceph decodes the migration fields of pg_pool_t and
the watermark of a redirect reply, and sends a request for an object
that has moved to the migration's target.  When a redirect moves a
PG's watermark, the requests in flight for the objects it passed are
sent again to the target, in the order they were first sent and with
their request ids, whichever OSD they were on: the source may have
applied one whose reply is still to come, and the target recognises
it.  A request its pool sends again goes to the source although its PG
has migrated, so that the source answers it from its log or redirects
it.  Watches are moved on a redirect.  A write for a migrated object
waits while the target is full, as for the base pool.

Zones.  An optimized EC pool in a stretch cluster can place its shards
per zone (pg_pool_t v35, num_zones).  read_from_replica=localize keeps
direct reads in the client's zone; balance uses all zones.  A pool
whose size is not a multiple of its number of zones is taken as a
single zone rather than failing the decode of the whole osdmap.

Dependencies
------------

The series is against the ceph-client testing branch, on top of v2 of
the revoke fixes ("libceph: fix receiving a reply that is revoked or
finished elsewhere").  It applies without them, but needs them at run
time: split reads give up sub-read replies part-way through on ordinary
osdmap changes, and every sub-read reply goes through the sparse read
path, which makes the bugs those patches fix easy to hit.

On the server side:

 - Patch 25 advertises bit 54 (OSD_STRETCH_ZONES, also known as
   POOL_MIGRATION, in feature incarnation 4) in the form defined by
   ceph PR 73794, which is under review.  With it, once the cluster's
   require_osd_release is raised to the release that carries it, this
   client gets pg_pool_t v35, and the OSDs allow it EC direct reads and
   stop correcting the EC shard it names; the epoch of that change makes
   clients resend their requests to optimized EC pools.  Until then, it
   gets an older pg_pool_t with no split-read flag and no migration
   fields, and reads through the primary.  I can hold patches 6 to 25
   until that PR is merged if you prefer.
 - EC direct reads need ceph PRs 72016 and 72651 and the
   GET_INTERNAL_VERSIONS_V2 op, all in Ceph main.
 - Pool migration needs ceph PR 69112 (merged).  Reads from replicas
   and shards during a migration rely on ceph PR 72783 (under review):
   without it, a replica can serve an object that has already moved.
 - Zones need ceph PR 72643 (merged).
 - Sparse reads of an EC pool through the primary report a hole as data
   until ceph PR 71288 (under review), as in mainline today.  Encrypted
   CephFS on an EC pool needs that PR.

Not included: splitting a large read across the replicas of a
replicated pool, which Objecter also does.  read_from_replica on a
replicated pool still sends each read to one replica.

Testing
-------

All local runs used KVM guests with debug kernels (KASAN, lockdep),
against clusters built from Ceph Reef, Squid, Tentacle, Umbrella and
main, and from main with ceph PR 73794.  Some runs used an earlier
revision of the series, or kernels with follow-on patches on top (CRUSH
MSR support and later release feature bits, to be posted separately);
each item says which.

 - Each patch builds with W=1, and the series also for i386.  KUnit
   tests, kept on a separate branch and not part of this series (100
   tests, also run with KASAN), cover the interval checks, peering CRUSH
   rules and zone changes, a full target pool, tiered and dedup pools,
   pools not made of equal zones, the resends on a migration redirect
   and to a migration's source, split reads during a migration, the
   assembly of split reads and of their extent maps, malformed shard
   extent maps, and aborted and timed-out split reads.  Each fails
   without the code it covers.
 - Compatibility, on an earlier revision: RBD and CephFS on replicated,
   EC and optimized EC pools, over msgr1 and msgr2, with and without
   read_from_replica, against every release above, and a pool migrated
   under I/O against main with ceph PR 73794.  All pass.  EC direct and
   split reads were taken against the PR 73794 build, and the client
   read through the primary against the others.
   Rolling upgrades under krbd and CephFS I/O (Reef to Squid, Squid to
   Tentacle, Tentacle to Umbrella, Umbrella and Tentacle to main) pass.
 - Primary-first pg_temp (patch 9), on this revision's code with debug
   output added: an optimized EC pool (2+1 and 4+2, 64 PGs) with one or
   two OSDs down, so that 16 to 21 PGs have their primary on a shard
   other than the first.  Against main with ceph PR 73794 the series
   passes; without patch 9 the first write to such a PG hangs.  The same
   with the cluster's switch to the new pool format under I/O: the
   client moves from pg_pool_t v29 to v35 at that epoch with no failed
   or timed-out request, and without patch 9 its requests hang after the
   switch.  Against the released versions, which give this client v29 or
   v30, it passes with and without patch 9.
 - Interval changes (patches 1 and 3), on an earlier revision: min_size
   and "ceph osd pool stretch set/unset" changed 16 times under
   read_from_replica=balance, about 3,900 reads each, on a replicated
   pool and, for min_size, on an optimized EC pool with direct and split
   reads: no read hangs.  Without the series, 3 to 5 reads per run ran
   into osd_request_timeout.
 - Pool migration, on an earlier revision: a replicated and an
   optimized EC pool migrated under a write and read-back loop with
   read_from_replica=balance, 40 of 40 cycles each, no wrong data, and
   direct and split reads carried on during the migration.  With only
   the migration target full, writes waited and went on when the quota
   was lifted; with abort_on_full they failed with ENOSPC.  With
   replicas held behind and another client overwriting each object as
   it moved: no stale read against a server with ceph PR 72783, 8 stale
   reads in 16 objects against one without it.
 - Split reads racing writes, on an earlier revision: 200 split reads,
   none torn, 71 fell back to the primary; no kmemleak report.
 - Sparse reads, on an earlier revision: an encrypted CephFS file with
   a hole on an optimized EC 2+1 pool, read through the primary, from
   one shard and split.  The direct and split reads are right on every
   server; through the primary, reads inside the hole are right only
   with ceph PR 71288.
 - Teuthology, on the Ceph lab's test nodes, with kernels carrying this
   series and the follow-on patches: krbd/basic 12 of 12,
   krbd/thrash 10 of 12 (the 2 failures, an object map check in
   diff_continuous, also occur with the testing kernel), and the
   kernel-client jobs of fs:workload 8 of 8.
 - New teuthology suites for these features are in ceph PR 74403
   (draft): a pool migration thrasher (migration-thrash, fsx-migration),
   watches across a migration (linger-migration), EC pools over zones
   (zoned, zoned-replica, fsx-stretch), direct-read error paths
   (direct-read-errors), and krbd/thrash and kcephfs with EC data pools
   and read_from_replica.  Their workunits measure that direct and split
   reads were actually taken, through a debugfs counter that is kept on
   a test branch and is not part of this series.  They ran on the Ceph
   lab's test nodes on 8 and 9 December with this revision of the
   series, on top of v1 of the revoke fixes, against main with ceph PR
   73794.  All passed (migration-thrash, fsx-migration, zoned,
   zoned-replica, fsx-stretch, fsx-ec and kcephfs-ec 1 of 1,
   linger-migration 2 of 2, direct-read-errors 8 of 8), except
   xfstests-ec, which failed 12 of 309 tests, the same 12 that krbd's
   xfstests job fails with the testing kernel on a replicated image, and
   krbd/thrash at 25 of 32, the 7 failures being the diff_continuous
   object map check.  The counters showed, for example, 354 direct and
   111 split reads in a two-zone pool, 1,376 direct and 688 split reads
   under the migration thrasher, and 55,104 direct and 27,552 split
   reads under kcephfs-ec.  An earlier revision ran the same suites on
   25 and 26 November.

Not covered by a cluster test, only by KUnit: the order of requests
re-sent from several OSDs on a migration redirect, pools whose size is
not a multiple of their zones, a change of a pool's number of zones,
reads of tiered and dedup pools, and a peering CRUSH rule change under
EC direct reads (the monitors refuse "ceph osd pool stretch set" on an
EC pool).

The patches were written with Claude Code, an AI coding assistant,
porting Objecter's handling of these features to libceph.  It also
wrote their descriptions and the tests, and ran the tests above.

---
Alex Ainscow (25):
      libceph: check for a new interval for a read sent to a replica
      libceph: hold a write while the pool it is sent to is full
      libceph: treat a change of a pool's peering CRUSH rules as a new interval
      libceph: decode a pool's tiering and dedup tier
      libceph: read from the primary of a tier, a pool with tiers or a dedup pool
      libceph: define SERVER_OCTOPUS through SERVER_UMBRELLA feature bits
      libceph: decode pg_pool_t v32 and v33
      libceph: decode pg_pool_t v34
      libceph: undo the primary-first pg_temp order of optimized EC pools
      libceph: treat enabling EC optimizations on a pool as a new interval
      libceph: decode the migration watermark of a redirect reply
      libceph: follow pool migrations
      libceph: keep the migration watermarks of redirected requests
      libceph: show pool migrations in debugfs
      libceph: move linger requests on a pool migration redirect
      libceph: add GET_INTERNAL_VERSIONS_V2 op and EC direct read flags
      libceph: let a reply carry data for more than one op
      ceph: read from the primary when the object version is needed
      libceph: support for EC direct reads
      libceph: support one-shot requests to a given shard
      libceph: split EC direct reads across shards
      libceph: decode pg_pool_t v35
      libceph: support for EC direct reads in pools over zones
      libceph: stop attempting EC split reads against pre-V2 OSDs
      libceph: advertise SERVER_OCTOPUS and OSD_STRETCH_ZONES

 fs/ceph/file.c                     |    9 +
 include/linux/ceph/ceph_features.h |   22 +-
 include/linux/ceph/decode.h        |   20 +
 include/linux/ceph/osd_client.h    |   28 +
 include/linux/ceph/osdmap.h        |   64 ++
 include/linux/ceph/rados.h         |    7 +
 net/ceph/debugfs.c                 |   11 +
 net/ceph/osd_client.c              | 2004 ++++++++++++++++++++++++++++++++++--
 net/ceph/osdmap.c                  |  369 ++++++-
 9 files changed, 2406 insertions(+), 128 deletions(-)
---
base-commit: 3f90412e989cb381d4bf96260468f5c7b2d08655
change-id: 20261208-libceph-ec-direct-reads-pool-migration-a2c257b37c43
prerequisite-change-id: 20261207-b4-libceph-revoke-fixes-5e27be2408a6:v2
prerequisite-patch-id: 8bb02787d1b7f8adcc25d5289306a0268019310e
prerequisite-patch-id: 008298cf7d8fef9b74066cf2e8bb34f04567e7d6
prerequisite-patch-id: ffaefbcf5e748f31cec161123d53f166645d8c58
prerequisite-patch-id: 20a74b5485f697c4a400d6853bf15c30352b4124
prerequisite-patch-id: 783e27e9981dd3ef3f9a207c364af3ae0ef8a01b
prerequisite-patch-id: 5ca10110b7769b82eae62d6b9f9e3d78a5fc0aa8
prerequisite-patch-id: ce88858ac69fd2f7fd5dd41a2b5d39833979b2fc
prerequisite-patch-id: 1789a94448ac19de3f4a8e5d5b740446870e963e

Best regards,
--  
Alex Ainscow <aainscow@uk.ibm.com>

