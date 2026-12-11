library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity elevator_top is
    generic (
        CLK_FREQ_HZ    : positive := 50_000_000;
        TRAVEL_SEC     : positive := 2;
        DOOR_OPEN_SEC  : positive := 5;
        DOOR_CLOSE_SEC : positive := 1
    );
    port (
        clk             : in  std_logic;
        rst             : in  std_logic;
        cab_req         : in  std_logic_vector(3 downto 0);
        hall_up_req     : in  std_logic_vector(2 downto 0);
        hall_dn_req     : in  std_logic_vector(2 downto 0);
        obstacle_sensor : in  std_logic;
        emergency       : in  std_logic;
        fire_detect     : in  std_logic;
        fire_clear      : in  std_logic;
        view_sel        : in  std_logic_vector(1 downto 0);
        motor_up        : out std_logic;
        motor_down      : out std_logic;
        door_open       : out std_logic;
        door_closing    : out std_logic;
        door_closed     : out std_logic;
        eta_valid       : out std_logic;
        led_dir_up      : out std_logic;
        led_dir_down    : out std_logic;
        led_emergency   : out std_logic;
        led_fire        : out std_logic;
        seg3            : out std_logic_vector(6 downto 0);
        seg2            : out std_logic_vector(6 downto 0);
        seg1            : out std_logic_vector(6 downto 0);
        seg0            : out std_logic_vector(6 downto 0)
    );
end entity elevator_top;

architecture structural of elevator_top is
    signal tick_1s            : std_logic := '0';
    signal emergency_active   : std_logic := '0';
    signal fire_active        : std_logic := '0';

    signal cab_reg            : std_logic_vector(3 downto 0) := (others => '0');
    signal up_reg             : std_logic_vector(2 downto 0) := (others => '0');
    signal dn_reg             : std_logic_vector(2 downto 0) := (others => '0');
    signal req_count          : unsigned(3 downto 0) := (others => '0');

    signal clear_en           : std_logic := '0';
    signal clear_floor        : unsigned(2 downto 0) := to_unsigned(1, 3);
    signal clear_cab          : std_logic := '0';
    signal clear_up           : std_logic := '0';
    signal clear_dn           : std_logic := '0';

    signal curr_floor         : unsigned(2 downto 0) := to_unsigned(1, 3);
    signal curr_dir           : std_logic_vector(1 downto 0) := "00";
    signal is_moving          : std_logic := '0';
    signal move_rem_sec       : unsigned(7 downto 0) := (others => '0');

    signal target_valid       : std_logic := '0';
    signal target_floor       : unsigned(2 downto 0) := (others => '0');
    signal next_dir           : std_logic_vector(1 downto 0) := "00";
    signal serve_here         : std_logic := '0';

    signal door_open_cmd      : std_logic := '0';
    signal fire_hold_open     : std_logic := '0';
    signal fire_force_close   : std_logic := '0';
    signal door_open_i        : std_logic := '0';
    signal door_closing_i     : std_logic := '0';
    signal door_closed_i      : std_logic := '1';
    signal door_open_rem_sec  : unsigned(7 downto 0) := (others => '0');
    signal door_total_rem_sec : unsigned(7 downto 0) := (others => '0');

    signal stop_inc           : std_logic := '0';
    signal stop_count         : unsigned(6 downto 0) := (others => '0');

    signal eta_sec            : unsigned(13 downto 0) := (others => '0');
    signal eta_valid_i        : std_logic := '0';
begin
    u_clock_divider : entity work.clock_divider
        generic map (
            CLK_FREQ_HZ => CLK_FREQ_HZ,
            TICK_HZ     => 1
        )
        port map (
            clk     => clk,
            rst     => rst,
            pause   => emergency_active,
            tick_1s => tick_1s
        );

    u_safety_controller : entity work.safety_controller
        port map (
            clk              => clk,
            rst              => rst,
            emergency_in     => emergency,
            fire_detect      => fire_detect,
            fire_clear       => fire_clear,
            emergency_active => emergency_active,
            fire_active      => fire_active,
            led_emergency    => led_emergency,
            led_fire         => led_fire
        );

    u_request_manager : entity work.request_manager
        port map (
            clk              => clk,
            rst              => rst,
            cab_req          => cab_req,
            hall_up_req      => hall_up_req,
            hall_dn_req      => hall_dn_req,
            fire_active      => fire_active,
            emergency_active => emergency_active,
            clear_en         => clear_en,
            clear_floor      => clear_floor,
            clear_cab        => clear_cab,
            clear_up         => clear_up,
            clear_dn         => clear_dn,
            cab_reg          => cab_reg,
            up_reg           => up_reg,
            dn_reg           => dn_reg,
            req_count        => req_count
        );

    u_scan_scheduler : entity work.scan_scheduler
        port map (
            curr_floor   => curr_floor,
            curr_dir     => curr_dir,
            is_moving    => is_moving,
            fire_active  => fire_active,
            cab_reg      => cab_reg,
            up_reg       => up_reg,
            dn_reg       => dn_reg,
            target_valid => target_valid,
            target_floor => target_floor,
            next_dir     => next_dir,
            serve_here   => serve_here
        );

    u_door_controller : entity work.door_controller
        generic map (
            DOOR_OPEN_SEC  => DOOR_OPEN_SEC,
            DOOR_CLOSE_SEC => DOOR_CLOSE_SEC
        )
        port map (
            clk                => clk,
            rst                => rst,
            tick_1s            => tick_1s,
            emergency_active   => emergency_active,
            open_cmd           => door_open_cmd,
            fire_hold_open     => fire_hold_open,
            fire_force_close   => fire_force_close,
            obstacle_sensor    => obstacle_sensor,
            door_open          => door_open_i,
            door_closing       => door_closing_i,
            door_closed        => door_closed_i,
            door_open_rem_sec  => door_open_rem_sec,
            door_total_rem_sec => door_total_rem_sec
        );

    u_motion_controller : entity work.motion_controller
        generic map (
            TRAVEL_SEC => TRAVEL_SEC
        )
        port map (
            clk              => clk,
            rst              => rst,
            tick_1s          => tick_1s,
            emergency_active => emergency_active,
            fire_active      => fire_active,
            door_closed      => door_closed_i,
            door_open        => door_open_i,
            target_valid     => target_valid,
            target_floor     => target_floor,
            next_dir         => next_dir,
            serve_here       => serve_here,
            cab_reg          => cab_reg,
            up_reg           => up_reg,
            dn_reg           => dn_reg,
            curr_floor       => curr_floor,
            curr_dir         => curr_dir,
            is_moving        => is_moving,
            move_rem_sec     => move_rem_sec,
            motor_up         => motor_up,
            motor_down       => motor_down,
            door_open_cmd    => door_open_cmd,
            fire_hold_open   => fire_hold_open,
            fire_force_close => fire_force_close,
            stop_inc         => stop_inc,
            clear_en         => clear_en,
            clear_floor      => clear_floor,
            clear_cab        => clear_cab,
            clear_up         => clear_up,
            clear_dn         => clear_dn,
            led_dir_up       => led_dir_up,
            led_dir_down     => led_dir_down
        );

    u_stop_counter : entity work.stop_counter
        port map (
            clk              => clk,
            rst              => rst,
            inc_en           => stop_inc,
            emergency_active => emergency_active,
            stop_count       => stop_count
        );

    u_eta_calculator : entity work.eta_calculator
        generic map (
            TRAVEL_SEC => TRAVEL_SEC
        )
        port map (
            curr_floor         => curr_floor,
            target_floor       => target_floor,
            target_valid       => target_valid,
            is_moving          => is_moving,
            move_rem_sec       => move_rem_sec,
            door_closed        => door_closed_i,
            door_total_rem_sec => door_total_rem_sec,
            emergency_active   => emergency_active,
            fire_active        => fire_active,
            eta_sec            => eta_sec,
            eta_valid          => eta_valid_i
        );

    u_display_controller : entity work.display_controller
        port map (
            view_sel          => view_sel,
            curr_floor        => curr_floor,
            target_floor      => target_floor,
            target_valid      => target_valid,
            req_count         => req_count,
            stop_count        => stop_count,
            eta_sec           => eta_sec,
            eta_valid         => eta_valid_i,
            door_open_rem_sec => door_open_rem_sec,
            seg3              => seg3,
            seg2              => seg2,
            seg1              => seg1,
            seg0              => seg0
        );

    door_open    <= door_open_i;
    door_closing <= door_closing_i;
    door_closed  <= door_closed_i;
    eta_valid    <= eta_valid_i;
end architecture structural;
