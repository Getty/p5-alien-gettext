package Alien::gettext;
# ABSTRACT: Find or build the GNU gettext command-line tools

our $VERSION = '0.004';

use parent 'Alien::Base';

1;

=encoding utf8

=head1 SYNOPSIS

    use Alien::gettext;
    use Env qw( @PATH );

    unshift @PATH, Alien::gettext->bin_dir;

=head1 DESCRIPTION

This distribution provides the GNU gettext utilities via L<Alien::Base>. It
will either use the system gettext if available, or download
and build it from source.

The gettext utilities include C<msgfmt>, C<msgmerge>, C<xgettext>, and other
tools for working with translation files.

=head1 PLATFORMS

Linux, the BSDs, macOS, Solaris and Cygwin. Native Windows (C<MSWin32>, for
example Strawberry Perl) is not supported for now: Strawberry ships no gettext
tools and building them there does not work. C<Makefile.PL> reports
C<OS unsupported> on it and writes no Makefile.

=head1 METHODS

This module inherits all methods from L<Alien::Base>.

=cut
