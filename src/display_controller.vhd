library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity display_controller is
    port (
        view_sel          : in  std_logic_vector(1 downto 0);
        curr_floor        : in  unsigned(2 downto 0);
        target_floor      : in  unsigned(2 downto 0);
        target_valid      : in  std_logic;
        req_count         : in  unsigned(3 downto 0);
        stop_count        : in  unsigned(6 downto 0);
        eta_sec           : in  unsigned(13 downto 0);
        eta_valid         : in  std_logic;
        door_open_rem_sec : in  unsigned(7 downto 0);
        seg3              : out std_logic_vector(6 downto 0);
        seg2              : out std_logic_vector(6 downto 0);
        seg1              : out std_logic_vector(6 downto 0);
        seg0              : out std_logic_vector(6 downto 0)
    );
end entity display_controller;

architecture structural of display_controller is
    signal curr_bin : unsigned(13 downto 0);
    signal tgt_bin  : unsigned(13 downto 0);
    signal req_bin  : unsigned(13 downto 0);
    signal stop_bin : unsigned(13 downto 0);
    signal eta_bin  : unsigned(13 downto 0);
    signal door_bin : unsigned(13 downto 0);

    signal curr_tens, curr_ones : std_logic_vector(3 downto 0);
    signal tgt_tens, tgt_ones   : std_logic_vector(3 downto 0);
    signal req_tens, req_ones   : std_logic_vector(3 downto 0);
    signal stop_tens, stop_ones : std_logic_vector(3 downto 0);
    signal eta_th, eta_hu, eta_te, eta_on   : std_logic_vector(3 downto 0);
    signal door_th, door_hu, door_te, door_on : std_logic_vector(3 downto 0);

    signal sel_bcd : std_logic_vector(15 downto 0);
begin
    curr_bin <= resize(curr_floor, 14);
    tgt_bin  <= resize(target_floor, 14) when target_valid = '1' else (others => '0');
    req_bin  <= resize(req_count, 14);
    stop_bin <= resize(stop_count, 14);
    eta_bin  <= eta_sec when eta_valid = '1' else (others => '0');
    door_bin <= resize(door_open_rem_sec, 14);

    u_bcd_curr : entity work.bin_to_bcd
        port map (
            bin_in    => curr_bin,
            thousands => open,
            hundreds  => open,
            tens      => curr_tens,
            ones      => curr_ones
        );

    u_bcd_tgt : entity work.bin_to_bcd
        port map (
            bin_in    => tgt_bin,
            thousands => open,
            hundreds  => open,
            tens      => tgt_tens,
            ones      => tgt_ones
        );

    u_bcd_req : entity work.bin_to_bcd
        port map (
            bin_in    => req_bin,
            thousands => open,
            hundreds  => open,
            tens      => req_tens,
            ones      => req_ones
        );

    u_bcd_stop : entity work.bin_to_bcd
        port map (
            bin_in    => stop_bin,
            thousands => open,
            hundreds  => open,
            tens      => stop_tens,
            ones      => stop_ones
        );

    u_bcd_eta : entity work.bin_to_bcd
        port map (
            bin_in    => eta_bin,
            thousands => eta_th,
            hundreds  => eta_hu,
            tens      => eta_te,
            ones      => eta_on
        );

    u_bcd_door : entity work.bin_to_bcd
        port map (
            bin_in    => door_bin,
            thousands => door_th,
            hundreds  => door_hu,
            tens      => door_te,
            ones      => door_on
        );

    -- Pure combinational view multiplexer
    with view_sel select sel_bcd <=
        (curr_tens & curr_ones & tgt_tens & tgt_ones) when "00",
        (req_tens  & req_ones  & stop_tens & stop_ones) when "01",
        (eta_th    & eta_hu    & eta_te    & eta_on)    when "10",
        (door_th   & door_hu   & door_te   & door_on)   when "11",
        (others => '0') when others;

    u_seg3 : entity work.seven_seg_decoder
        port map (bcd => sel_bcd(15 downto 12), seg => seg3);

    u_seg2 : entity work.seven_seg_decoder
        port map (bcd => sel_bcd(11 downto 8), seg => seg2);

    u_seg1 : entity work.seven_seg_decoder
        port map (bcd => sel_bcd(7 downto 4), seg => seg1);

    u_seg0 : entity work.seven_seg_decoder
        port map (bcd => sel_bcd(3 downto 0), seg => seg0);
end architecture structural;
