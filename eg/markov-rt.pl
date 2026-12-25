#!/usr/bin/env perl

# ClockDaemon worker

use v5.40;
use Data::Dumper::Compact qw(ddc);
use MIDI::ClockDaemon ();
use Music::Chord::Progression ();
use Music::Note ();

my $port_name = shift || die "Usage: $0 midi_port_substring [channel] [udp_port] [beats_per_bar]\n";
my $channel   = shift // 1;
my $udp_port  = shift // 9000;
my $beats     = shift // 2;

my $bars = 0;
my @progression;

my $c = MIDI::ClockDaemon->new(
    port_name => $port_name,
    port_num  => $udp_port,
    verbose   => 1,
);

my $prog = Music::Chord::Progression->new(
    markov => [
        [qw(0 0 0 0.1 0.65 0.25 0)],
        [qw(0 0 0 0 0 0 0)],
        [qw(0 0 0 0 0 0 0)],
        [qw(0.65 0 0 0 0.25 0.1 0)],
        [qw(0.1 0 0 0.25 0 0.65 0)],
        [qw(0.25 0 0 0.65 0.1 0 0)],
        [qw(0 0 0 0 0 0 0)],
    ],
    max     => 4,
    # tonic   => 0,
    resolve => 0,
    verbose => 1,
);

my $fresh = sub {
    @progression = map {
        [ map { Music::Note->new($_, 'ISO')->format('midinum') } @$_ ]
    } $prog->generate->@*;
    return @progression;
};
@progression = $fresh->();

my $i = 0;
my @active;

my $cb = sub ($self, $tick) {
    return if $tick % ($self->ppqn * $beats);

    $self->midi_out->note_off($channel - 1, $_, 0) for @active;

    @active = $progression[ $i++ % @progression ]->@*;
    say ddc \@active;

    $self->midi_out->note_on($channel - 1, $_, 100) for @active;

    if ($bars % 4 == 0) {
        @progression = $fresh->();
    }
    $bars++;
};

$c->invoke_worker($cb);