#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;
use Test::Alien::Build;
use Config;
use Path::Tiny qw( tempdir );

# Which make the share build runs, decided by the alienfile at load time.
# gettext >= 0.24 writes its po/ Makefiles with "VAR != command"; the fake
# makes below answer the alienfile's probe the way the real ones do, so the
# choice is checked without a Solaris or BSD box.

plan skip_all => 'the fake makes are /bin/sh scripts' if $^O eq 'MSWin32';
plan skip_all => 'perl builds with '.$Config{make}.', the fakes stand in for make'
  unless $Config{make} eq 'make';

# Solaris make: no --version, and "VAR != command" is a fatal reader error.
my $solaris_make = <<'SH';
#!/bin/sh
case "$1" in
  --version) echo "make: Unknown option \`--version'" >&2; exit 1;;
esac
echo 'make: Fatal error in reader: Makefile, line 1: Badly formed macro assignment' >&2
exit 1
SH

# BSD make: no --version, but it reads "VAR != command".
my $bsd_make = <<'SH';
#!/bin/sh
case "$1" in
  --version) echo 'make: unknown option -- -' >&2; exit 2;;
esac
exit 0
SH

my $gnu_make = <<'SH';
#!/bin/sh
case "$1" in
  --version) echo 'GNU Make 4.4.1'; exit 0;;
esac
exit 0
SH

# GNU Make 3.81 (macOS /usr/bin/make): calls itself GNU Make, but reads
# "PROBE != echo yes" as a variable named "PROBE !", so the probe fails.
my $gnu381_make = <<'SH';
#!/bin/sh
case "$1" in
  --version) echo 'GNU Make 3.81'; exit 0;;
esac
echo 'test "" = yes' >&2
exit 2
SH

# Load the alienfile with nothing on PATH but the given fake makes.
sub load_with_makes {
  my ( %makes ) = @_;
  my $bin = tempdir;
  for my $name (keys %makes) {
    my $file = $bin->child($name);
    $file->spew($makes{$name});
    $file->chmod(0755);
  }
  local $ENV{PATH} = "$bin";
  return alienfile filename => 'alienfile';
}

subtest 'Solaris make with gmake on PATH: builds with gmake' => sub {
  my $build = load_with_makes( make => $solaris_make, gmake => $gnu_make );
  is $build->meta->interpolator->interpolate('%{make}'), 'gmake', 'make helper is gmake';
  ok !exists $build->requires('share')->{'Alien::gmake'}, 'no Alien::gmake needed';
};

subtest 'Solaris make without a GNU make: needs Alien::gmake' => sub {
  my $build = load_with_makes( make => $solaris_make );
  ok exists $build->requires('share')->{'Alien::gmake'}, 'share build requires Alien::gmake';
};

subtest 'BSD make reads gettext Makefiles: keeps the native make' => sub {
  my $build = load_with_makes( make => $bsd_make, gmake => $gnu_make );
  is $build->meta->interpolator->interpolate('%{make}'), 'make', 'make helper stays make';
  ok !exists $build->requires('share')->{'Alien::gmake'}, 'no Alien::gmake needed';
};

subtest 'GNU Make 3.81 only: needs Alien::gmake, not the old make' => sub {
  my $build = load_with_makes( make => $gnu381_make );
  ok exists $build->requires('share')->{'Alien::gmake'}, 'share build requires Alien::gmake';
};

subtest 'GNU Make 3.81 as make, newer gmake on PATH: builds with gmake' => sub {
  my $build = load_with_makes( make => $gnu381_make, gmake => $gnu_make );
  is $build->meta->interpolator->interpolate('%{make}'), 'gmake', 'make helper is gmake';
  ok !exists $build->requires('share')->{'Alien::gmake'}, 'no Alien::gmake needed';
};

subtest 'Alien::gmake hands back make 3.81: build stops before configure' => sub {
  my $bin = tempdir;
  $bin->child('make')->spew($gnu381_make);
  $bin->child('make')->chmod(0755);
  my $lib = tempdir;
  $lib->child('Alien')->mkpath;
  $lib->child('Alien', 'gmake.pm')->spew(
    "package Alien::gmake; sub exe { '$bin/make' } 1;\n");
  local @INC = ( "$lib", @INC );
  my $build = load_with_makes( make => $gnu381_make );
  ok exists $build->requires('share')->{'Alien::gmake'}, 'falls back to Alien::gmake';
  my ($guard) = @{ $build->meta->{hook}{build} }[0];
  my $err = do {
    local $@;
    eval { $guard->execute($build) };
    $@;
  };
  like $err, qr/needs a make that reads 'VAR != cmd'; found GNU Make 3\.81;/, 'names the make version';
};

done_testing;
