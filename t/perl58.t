#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;
use File::Find ();

# The dist declares no minimum perl, so smokers build it on perl 5.8. The
# alienfile, the Makefile.PL header in dist.ini and every file under t/ and lib/ must stay free of syntax that
# only perl 5.10 knows: perl 5.8 reads "//" as an empty pattern and fails
# far from the cause.

my @files = ( 'alienfile', 'dist.ini' );
File::Find::find( sub { push @files, $File::Find::name if /\.(?:pm|t)\z/ },
  't', 'lib' );

# Source with comments, POD and quoted strings blanked, so a word inside
# prose or a string is not taken for code.
sub code_of {
  my ( $file ) = @_;
  open my $fh, '<', $file or die "$file: $!";
  my ( $code, $pod ) = ( '', 0 );
  while ( <$fh> ) {
    # dist.ini: only the Makefile.PL header (perl code) is checked
    if ( $file eq 'dist.ini' ) {
      $code .= "$1\n" if /^header\s*=\s?(.*)$/;
      next;
    }
    $pod = /^=(?!cut\b)[a-z]/ ? 1 : /^=cut\b/ ? 0 : $pod;
    next if $pod || /^=cut\b/ || /^\s*#/;
    s/'(?:[^'\\]|\\.)*'/''/g;
    s/"(?:[^"\\]|\\.)*"/""/g;
    $code .= $_;
  }
  return $code;
}

my %five10 = (
  'defined-or (// or //=)'  => qr!(?:^|[\s)\]\}])//=?(?:\s|$)!,
  'say'                     => qr/^\s*say\b/m,
  'state variable'          => qr/\bstate\s+[\$\@%]/,
  '\\K or \\R in a pattern' => qr/\\[KR]/,
  'named capture'           => qr/\(\?<[A-Za-z_]/,
  'yada yada'               => qr/^\s*\.\.\.\s*;?\s*$/m,
  'use v5.10 or later'      => qr/\buse\s+v?5\.(?:01\d|[1-9]\d)/,
);

for my $file ( sort @files ) {
  next if $file eq 't/perl58.t';
  my $code = code_of( $file );
  for my $name ( sort keys %five10 ) {
    unlike( $code, $five10{$name}, "$file has no $name" );
  }
}

done_testing;
