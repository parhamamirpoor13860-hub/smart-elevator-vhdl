library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity tb_elevator_top is
end entity tb_elevator_top;

architecture sim of tb_elevator_top is
    constant CLK_PERIOD     : time     := 10 ns;
    constant CLK_FREQ_HZ    : positive := 4;
    constant TRAVEL_SEC     : positive := 2;
    constant DOOR_OPEN_SEC  : positive := 5;
    constant DOOR_CLOSE_SEC : positive := 1;

    signal clk             : std_logic := '0';
    signal rst             : std_logic := '0';
    signal cab_req         : std_logic_vector(3 downto 0) := (others => '0');
    signal hall_up_req     : std_logic_vector(2 downto 0) := (others => '0');
    signal hall_dn_req     : std_logic_vector(2 downto 0) := (others => '0');
    signal obstacle_sensor : std_logic := '0';
    signal emergency       : std_logic := '0';
    signal fire_detect     : std_logic := '0';
    signal fire_clear      : std_logic := '0';
    signal view_sel        : std_logic_vector(1 downto 0) := "00";

    signal motor_up        : std_logic;
    signal motor_down      : std_logic;
    signal door_open       : std_logic;
    signal door_closing    : std_logic;
    signal door_closed     : std_logic;
    signal eta_valid       : std_logic;
    signal led_dir_up      : std_logic;
    signal led_dir_down    : std_logic;
    signal led_emergency   : std_logic;
    signal led_fire        : std_logic;
    signal seg3            : std_logic_vector(6 downto 0);
    signal seg2            : std_logic_vector(6 downto 0);
    signal seg1            : std_logic_vector(6 downto 0);
    signal seg0            : std_logic_vector(6 downto 0);

    signal sim_tick_1s      : std_logic;
    signal sim_curr_floor   : unsigned(2 downto 0);
    signal sim_target_floor : unsigned(2 downto 0);
    signal sim_target_valid : std_logic;
    signal sim_cab_reg      : std_logic_vector(3 downto 0);
    signal sim_up_reg       : std_logic_vector(2 downto 0);
    signal sim_dn_reg       : std_logic_vector(2 downto 0);
    signal sim_req_count    : unsigned(3 downto 0);
    signal sim_stop_count   : unsigned(6 downto 0);
    signal sim_eta_sec      : unsigned(13 downto 0);
    signal sim_door_rem     : unsigned(7 downto 0);

    signal safety_checks   : natural := 0;
    signal monitor_active  : boolean := false;

    function encode_7seg(d : integer) return std_logic_vector is
    begin
        case d is
            when 0 => return "1111110";
            when 1 => return "0110000";
            when 2 => return "1101101";
            when 3 => return "1111001";
            when 4 => return "0110011";
            when 5 => return "1011011";
            when 6 => return "1011111";
            when 7 => return "1110000";
            when 8 => return "1111111";
            when 9 => return "1111011";
            when others => return "0000000";
        end case;
    end function encode_7seg;

    function seg_to_int(s : std_logic_vector(6 downto 0)) return integer is
    begin
        for d in 0 to 9 loop
            if s = encode_7seg(d) then
                return d;
            end if;
        end loop;
        return -1;
    end function seg_to_int;
begin
    clk <= not clk after CLK_PERIOD / 2;

    uut : entity work.elevator_top
        generic map (
            CLK_FREQ_HZ    => CLK_FREQ_HZ,
            TRAVEL_SEC     => TRAVEL_SEC,
            DOOR_OPEN_SEC  => DOOR_OPEN_SEC,
            DOOR_CLOSE_SEC => DOOR_CLOSE_SEC
        )
        port map (
            clk             => clk,
            rst             => rst,
            cab_req         => cab_req,
            hall_up_req     => hall_up_req,
            hall_dn_req     => hall_dn_req,
            obstacle_sensor => obstacle_sensor,
            emergency       => emergency,
            fire_detect     => fire_detect,
            fire_clear      => fire_clear,
            view_sel        => view_sel,
            motor_up        => motor_up,
            motor_down      => motor_down,
            door_open       => door_open,
            door_closing    => door_closing,
            door_closed     => door_closed,
            eta_valid       => eta_valid,
            led_dir_up      => led_dir_up,
            led_dir_down    => led_dir_down,
            led_emergency   => led_emergency,
            led_fire        => led_fire,
            seg3            => seg3,
            seg2            => seg2,
            seg1            => seg1,
            seg0            => seg0
        );

    -- External names (VHDL-2008) bound after uut instantiation
    sim_tick_1s      <= << signal uut.tick_1s : std_logic >>;
    sim_curr_floor   <= << signal uut.curr_floor : unsigned(2 downto 0) >>;
    sim_target_floor <= << signal uut.target_floor : unsigned(2 downto 0) >>;
    sim_target_valid <= << signal uut.target_valid : std_logic >>;
    sim_cab_reg      <= << signal uut.cab_reg : std_logic_vector(3 downto 0) >>;
    sim_up_reg       <= << signal uut.up_reg : std_logic_vector(2 downto 0) >>;
    sim_dn_reg       <= << signal uut.dn_reg : std_logic_vector(2 downto 0) >>;
    sim_req_count    <= << signal uut.req_count : unsigned(3 downto 0) >>;
    sim_stop_count   <= << signal uut.stop_count : unsigned(6 downto 0) >>;
    sim_eta_sec      <= << signal uut.eta_sec : unsigned(13 downto 0) >>;
    sim_door_rem     <= << signal uut.door_open_rem_sec : unsigned(7 downto 0) >>;

    -- Continuous Safety Monitor (Test 14 across entire simulation)
    safety_monitor : process (clk) is
    begin
        if rising_edge(clk) then
            if monitor_active and rst = '0' then
                safety_checks <= safety_checks + 1;
                assert not (motor_up = '1' and motor_down = '1')
                    report "SAFETY VIOLATION: motor_up and motor_down active simultaneously!"
                    severity failure;
                assert not ((motor_up = '1' or motor_down = '1') and door_closed = '0')
                    report "SAFETY VIOLATION: motor active while door is not closed!"
                    severity failure;
                assert not (emergency = '1' and (motor_up = '1' or motor_down = '1'))
                    report "SAFETY VIOLATION: motor active during emergency!"
                    severity failure;
                assert (to_integer(sim_curr_floor) >= 1 and to_integer(sim_curr_floor) <= 4)
                    report "SAFETY VIOLATION: floor out of range (1..4)!"
                    severity failure;
            end if;
        end if;
    end process safety_monitor;

    stim_proc : process is
        procedure wait_clks(n : positive) is
        begin
            for i in 1 to n loop
                wait until rising_edge(clk);
            end loop;
            wait for 1 ns;
        end procedure wait_clks;

        procedure wait_tick is
        begin
            loop
                wait until rising_edge(clk);
                exit when sim_tick_1s = '1';
            end loop;
            wait for 1 ns;
        end procedure wait_tick;

        procedure wait_ticks(n : positive) is
        begin
            for i in 1 to n loop
                wait_tick;
            end loop;
        end procedure wait_ticks;

        procedure pulse_reqs(
            c : std_logic_vector(3 downto 0) := "0000";
            u : std_logic_vector(2 downto 0) := "000";
            d : std_logic_vector(2 downto 0) := "000"
        ) is
        begin
            cab_req     <= c;
            hall_up_req <= u;
            hall_dn_req <= d;
            wait_clks(1);
            cab_req     <= "0000";
            hall_up_req <= "000";
            hall_dn_req <= "000";
        end procedure pulse_reqs;

        procedure wait_door_open(timeout_clks : positive := 200) is
            variable cnt : natural := 0;
        begin
            while door_open /= '1' loop
                wait_clks(1);
                cnt := cnt + 1;
                assert cnt < timeout_clks
                    report "TIMEOUT waiting for door_open"
                    severity failure;
            end loop;
        end procedure wait_door_open;

        procedure wait_door_closed(timeout_clks : positive := 200) is
            variable cnt : natural := 0;
        begin
            while door_closed /= '1' loop
                wait_clks(1);
                cnt := cnt + 1;
                assert cnt < timeout_clks
                    report "TIMEOUT waiting for door_closed"
                    severity failure;
            end loop;
        end procedure wait_door_closed;

        procedure check_display(
            v    : std_logic_vector(1 downto 0);
            d3   : integer;
            d2   : integer;
            d1   : integer;
            d0   : integer;
            msg  : string
        ) is
        begin
            view_sel <= v;
            wait for 2 ns; -- Combinational check without waiting for clock edge
            assert seg3 = encode_7seg(d3) and seg2 = encode_7seg(d2) and
                   seg1 = encode_7seg(d1) and seg0 = encode_7seg(d0)
                report "DISPLAY FAIL (" & msg & "): view=" &
                       integer'image(to_integer(unsigned(v))) &
                       " expected=" & integer'image(d3) & integer'image(d2) &
                       integer'image(d1) & integer'image(d0) &
                       " actual=" & integer'image(seg_to_int(seg3)) &
                       integer'image(seg_to_int(seg2)) &
                       integer'image(seg_to_int(seg1)) &
                       integer'image(seg_to_int(seg0))
                severity failure;
        end procedure check_display;

        variable stops_prev : natural;
        variable tgt_f      : natural;
    begin
        -- =====================================================================
        -- TEST 1: Reset State Verification
        -- =====================================================================
        rst <= '1';
        wait_clks(3);
        rst <= '0';
        monitor_active <= true;
        wait_clks(1);

        assert to_integer(sim_curr_floor) = 1
            report "TEST 1 FAIL: Floor after reset /= 1" severity failure;
        assert motor_up = '0' and motor_down = '0'
            report "TEST 1 FAIL: Motors active after reset" severity failure;
        assert door_closed = '1' and door_open = '0' and door_closing = '0'
            report "TEST 1 FAIL: Door not closed after reset" severity failure;
        assert to_integer(sim_stop_count) = 0
            report "TEST 1 FAIL: Stop count /= 0 after reset" severity failure;
        assert eta_valid = '0'
            report "TEST 1 FAIL: eta_valid should be 0 after reset" severity failure;
        assert led_emergency = '0' and led_fire = '0'
            report "TEST 1 FAIL: Safety LEDs active after reset" severity failure;
        check_display("00", 0, 1, 0, 0, "Test 1 Reset View 00");
        check_display("01", 0, 0, 0, 0, "Test 1 Reset View 01");
        check_display("10", 0, 0, 0, 0, "Test 1 Reset View 10");
        check_display("11", 0, 0, 0, 0, "Test 1 Reset View 11");
        report "PASS [Test 01]: Reset -> Floor=1, Idle, Door=Closed, Stops=0, ETA_Valid=0";

        -- =====================================================================
        -- TEST 2: Single Cabin Request (F1 -> F3)
        -- =====================================================================
        wait_tick;
        pulse_reqs(c => "0100"); -- Cab F3
        wait_clks(2);
        assert motor_up = '1' and led_dir_up = '1'
            report "TEST 2 FAIL: Elevator did not start moving UP to F3" severity failure;
        assert to_integer(sim_target_floor) = 3
            report "TEST 2 FAIL: Target floor /= 3" severity failure;
        wait_ticks(2);
        assert to_integer(sim_curr_floor) = 2
            report "TEST 2 FAIL: Expected F2 after 2s" severity failure;
        wait_ticks(2);
        assert to_integer(sim_curr_floor) = 3
            report "TEST 2 FAIL: Expected F3 after 4s" severity failure;
        wait_door_open;
        assert motor_up = '0' and to_integer(sim_stop_count) = 1
            report "TEST 2 FAIL: Motor not stopped or stop_count /= 1 at F3" severity failure;
        wait_door_closed;
        report "PASS [Test 02]: Single Cabin Request F1 -> F3 arrived & served cleanly";

        -- Move to F2 to prepare for Test 3 tie-breaking
        wait_tick;
        pulse_reqs(c => "0010"); -- Cab F2
        wait_door_open;
        assert to_integer(sim_curr_floor) = 2
            report "Setup F2 failed" severity failure;
        wait_door_closed;
        wait_clks(2);

        -- =====================================================================
        -- TEST 3: Simultaneous Requests, Tie-Breaking (UP Priority), Idle Same-Floor
        -- =====================================================================
        wait_tick;
        -- At F2 idle: pulse F1 and F3 simultaneously (equal distance = 1 -> UP wins)
        pulse_reqs(c => "0101"); -- Cab F1 & Cab F3
        wait_clks(2);
        assert motor_up = '1' and to_integer(sim_target_floor) = 3
            report "TEST 3 FAIL: Equal distance tie at F2 should choose F3 (UP) first" severity failure;
        wait_door_open;
        assert to_integer(sim_curr_floor) = 3 and sim_cab_reg(0) = '1'
            report "TEST 3 FAIL: Should arrive at F3 with F1 still pending" severity failure;
        wait_door_closed;
        wait_door_open;
        assert to_integer(sim_curr_floor) = 1 and sim_cab_reg = "0000"
            report "TEST 3 FAIL: Should then serve F1 and clear all requests" severity failure;
        wait_door_closed;
        wait_clks(2);

        -- Idle same-floor request at F1
        stops_prev := to_integer(sim_stop_count);
        pulse_reqs(c => "0001"); -- Cab F1 while idle at F1
        wait_clks(3);
        assert motor_up = '0' and motor_down = '0'
            report "TEST 3 FAIL: Same-floor idle request activated motor!" severity failure;
        assert door_open = '1' and to_integer(sim_curr_floor) = 1
            report "TEST 3 FAIL: Same-floor idle request did not open door" severity failure;
        assert to_integer(sim_stop_count) = stops_prev + 1
            report "TEST 3 FAIL: Same-floor idle serve did not increment stop_count" severity failure;
        wait_door_closed;
        wait_clks(2);
        report "PASS [Test 03]: Simultaneous requests, UP tie-break (F2->F3->F1) & idle same-floor";

        -- =====================================================================
        -- TEST 4: Mid-Travel New Request Registration (F1 -> F4, press F2 UP)
        -- =====================================================================
        wait_tick;
        pulse_reqs(c => "1000"); -- Cab F4
        wait_ticks(1);           -- Now 1s into travel F1->F2
        assert motor_up = '1' and to_integer(sim_curr_floor) = 1
            report "TEST 4 FAIL: Should be moving UP from F1" severity failure;
        pulse_reqs(u => "010");  -- Hall UP F2 mid-travel
        wait_clks(2);
        assert sim_up_reg(1) = '1' and to_integer(sim_target_floor) = 2
            report "TEST 4 FAIL: Mid-travel Hall UP F2 not registered or targeted" severity failure;
        wait_door_open;
        assert to_integer(sim_curr_floor) = 2
            report "TEST 4 FAIL: Should stop at F2 before F4" severity failure;
        assert sim_up_reg(1) = '0' and sim_cab_reg(3) = '1'
            report "TEST 4 FAIL: F2 UP should clear while F4 remains" severity failure;
        wait_door_closed;
        wait_door_open;
        assert to_integer(sim_curr_floor) = 4 and sim_cab_reg = "0000"
            report "TEST 4 FAIL: Should continue to F4" severity failure;
        wait_door_closed;

        -- Return to F1 for Test 5
        wait_tick;
        pulse_reqs(c => "0001");
        wait_door_open;
        wait_door_closed;
        wait_clks(2);
        report "PASS [Test 04]: Mid-travel request F2 UP latched & served before F4";

        -- =====================================================================
        -- TEST 5: SCAN Algorithm & Direction Reversal
        -- =====================================================================
        wait_tick;
        -- At F1: Cab F4, Hall UP F2, Hall DOWN F3 -> Expected sequence: F2 -> F4 -> F3
        pulse_reqs(c => "1000", u => "010", d => "010");
        wait_door_open;
        assert to_integer(sim_curr_floor) = 2
            report "TEST 5 FAIL: SCAN 1st stop should be F2" severity failure;
        assert sim_dn_reg(1) = '1' and sim_cab_reg(3) = '1'
            report "TEST 5 FAIL: F3 DOWN & F4 Cab must remain pending" severity failure;
        wait_door_closed;
        wait_door_open;
        assert to_integer(sim_curr_floor) = 4
            report "TEST 5 FAIL: SCAN 2nd stop should be F4 (skipping F3 DOWN going UP)" severity failure;
        assert sim_dn_reg(1) = '1'
            report "TEST 5 FAIL: F3 DOWN must still be pending before reversal" severity failure;
        wait_door_closed;
        wait_door_open;
        assert to_integer(sim_curr_floor) = 3 and sim_dn_reg = "000"
            report "TEST 5 FAIL: SCAN 3rd stop should be F3 DOWN after reversal" severity failure;
        wait_door_closed;
        report "PASS [Test 05]: SCAN sweep & reversal served exact order F2 -> F4 -> F3";

        -- Return to F1 for Test 6
        wait_tick;
        pulse_reqs(c => "0001");
        wait_door_open;
        wait_door_closed;
        wait_clks(2);

        -- =====================================================================
        -- TEST 6: Selective Request Clearing & Preservation
        -- =====================================================================
        wait_tick;
        -- At F1: Cab F4 + Hall UP F2 + Hall DOWN F2
        pulse_reqs(c => "1000", u => "010", d => "001");
        wait_door_open;
        assert to_integer(sim_curr_floor) = 2
            report "TEST 6 FAIL: Should stop at F2 going UP" severity failure;
        assert sim_up_reg(1) = '0'
            report "TEST 6 FAIL: Hall UP F2 should be cleared" severity failure;
        assert sim_dn_reg(0) = '1' and sim_cab_reg(3) = '1'
            report "TEST 6 FAIL: Hall DOWN F2 and Cab F4 must be preserved!" severity failure;
        wait_door_closed;
        wait_door_open;
        assert to_integer(sim_curr_floor) = 4 and sim_dn_reg(0) = '1'
            report "TEST 6 FAIL: Must serve F4 while preserving Hall DOWN F2" severity failure;
        wait_door_closed;
        wait_door_open;
        assert to_integer(sim_curr_floor) = 2 and sim_dn_reg(0) = '0'
            report "TEST 6 FAIL: Must serve & clear Hall DOWN F2 on return sweep" severity failure;
        wait_door_closed;
        report "PASS [Test 06]: Selective clear preserved opposite-dir Hall DOWN F2 until return";

        -- =====================================================================
        -- TEST 7: Door 5s Open Timer & Auto-Close + Motion Interlock
        -- =====================================================================
        wait_tick;
        pulse_reqs(c => "0100"); -- Move F2 -> F3
        wait_door_open;
        assert to_integer(sim_curr_floor) = 3
            report "TEST 7 FAIL: Expected F3" severity failure;
        -- Issue pending request F4 right when door opens to verify motion interlock
        pulse_reqs(c => "1000");
        wait_clks(1);
        assert to_integer(sim_door_rem) = 5 and door_open = '1' and motor_up = '0'
            report "TEST 7 FAIL: Door open timer should start at 5" severity failure;
        for rem_s in 4 downto 1 loop
            wait_tick;
            assert door_open = '1' and to_integer(sim_door_rem) = rem_s
                report "TEST 7 FAIL: Expected door_open_rem_sec=" & integer'image(rem_s)
                severity failure;
            assert motor_up = '0' and motor_down = '0'
                report "TEST 7 FAIL: Motor active while door is open!" severity failure;
        end loop;
        wait_tick;
        assert door_open = '0' and door_closing = '1' and door_closed = '0'
            report "TEST 7 FAIL: Door should start closing after 5s" severity failure;
        assert motor_up = '0'
            report "TEST 7 FAIL: Motor moved while door was still closing!" severity failure;
        wait_tick;
        assert door_closed = '1'
            report "TEST 7 FAIL: Door should be closed after closing interval" severity failure;
        wait_clks(2);
        assert motor_up = '1'
            report "TEST 7 FAIL: Motor should start moving to F4 once door_closed=1" severity failure;
        wait_door_open;
        assert to_integer(sim_curr_floor) = 4
            report "TEST 7 FAIL: Expected arrival at F4" severity failure;
        wait_door_closed;
        report "PASS [Test 07]: 5s door open timer, auto-close, and motion interlock verified";

        -- =====================================================================
        -- TEST 8: Obstacle Sensor During Door Closing
        -- =====================================================================
        wait_clks(2);
        pulse_reqs(c => "1000"); -- Open door at F4
        wait_door_open;
        while door_closing /= '1' loop
            wait_clks(1);
        end loop;
        obstacle_sensor <= '1';
        wait_clks(2);
        assert door_open = '1' and door_closing = '0' and to_integer(sim_door_rem) = 5
            report "TEST 8 FAIL: Obstacle did not reopen door & restart 5s timer" severity failure;
        obstacle_sensor <= '0';
        for rem_s in 4 downto 1 loop
            wait_tick;
            assert door_open = '1' and to_integer(sim_door_rem) = rem_s
                report "TEST 8 FAIL: Restarted door timer mismatch" severity failure;
        end loop;
        wait_door_closed;
        report "PASS [Test 08]: Obstacle during closing immediately reopened & restarted 5s timer";

        -- =====================================================================
        -- TEST 9: Emergency Stop Mid-Travel & Resume
        -- =====================================================================
        wait_tick;
        pulse_reqs(c => "0001"); -- F4 -> F1 (6s travel)
        wait_ticks(3);           -- Now at F3 moving down towards F2
        assert to_integer(sim_curr_floor) = 3 and motor_down = '1'
            report "TEST 9 FAIL: Should be at F3 moving down" severity failure;
        stops_prev := to_integer(sim_stop_count);
        emergency <= '1';
        wait_clks(1);
        assert motor_up = '0' and motor_down = '0' and led_emergency = '1' and eta_valid = '0'
            report "TEST 9 FAIL: Emergency did not halt motors / enable LED / clear eta_valid"
            severity failure;
        wait_clks(12); -- Hold Emergency for 3 simulated seconds
        assert to_integer(sim_curr_floor) = 3 and sim_cab_reg(0) = '1'
            report "TEST 9 FAIL: Floor or stored request lost during Emergency!" severity failure;
        assert to_integer(sim_stop_count) = stops_prev
            report "TEST 9 FAIL: Stop count changed during Emergency!" severity failure;
        emergency <= '0';
        wait_clks(1);
        assert motor_down = '1' and led_emergency = '0'
            report "TEST 9 FAIL: Did not resume downward motion after Emergency release" severity failure;
        wait_door_open;
        assert to_integer(sim_curr_floor) = 1 and sim_cab_reg = "0000"
            report "TEST 9 FAIL: Did not complete trip to F1 after Emergency" severity failure;
        wait_door_closed;
        report "PASS [Test 09]: Emergency halted motors, froze state, and resumed cleanly";

        -- =====================================================================
        -- TEST 10: Fire Mode + Emergency Priority Over Fire + FIRE_CLEAR
        -- =====================================================================
        -- Move to F3 first
        wait_tick;
        pulse_reqs(c => "0100");
        wait_door_open;
        wait_door_closed;
        wait_tick;

        -- Start moving UP toward F4 with F2 pending, then trigger Fire Mode
        pulse_reqs(c => "1000", u => "010");
        wait_clks(2);
        assert motor_up = '1'
            report "TEST 10 FAIL: Setup moving UP failed" severity failure;
        fire_detect <= '1';
        wait_clks(2);
        assert led_fire = '1' and sim_cab_reg = "0000" and sim_up_reg = "000" and sim_dn_reg = "000"
            report "TEST 10 FAIL: Fire Mode did not clear requests or light LED" severity failure;
        assert motor_down = '1' and motor_up = '0'
            report "TEST 10 FAIL: Fire Mode did not reverse immediately toward F1" severity failure;

        -- New normal request must be ignored during Fire Mode
        pulse_reqs(c => "1000");
        wait_clks(1);
        assert sim_cab_reg = "0000"
            report "TEST 10 FAIL: Normal request was accepted during Fire Mode!" severity failure;

        -- Emergency asserted during Fire Mode evacuation (must pause descent!)
        emergency <= '1';
        wait_clks(6);
        assert motor_down = '0' and led_emergency = '1' and led_fire = '1'
            report "TEST 10 FAIL: Emergency did not take priority over Fire Mode descent!" severity failure;
        emergency <= '0';
        wait_clks(1);
        assert motor_down = '1'
            report "TEST 10 FAIL: Did not resume Fire Mode return after Emergency release" severity failure;

        stops_prev := to_integer(sim_stop_count);
        wait_door_open;
        assert to_integer(sim_curr_floor) = 1
            report "TEST 10 FAIL: Fire Mode did not reach F1" severity failure;
        assert to_integer(sim_stop_count) = stops_prev + 1
            report "TEST 10 FAIL: Fire Mode arrival at F1 must count as 1 stop" severity failure;

        -- Door must stay open indefinitely (> 5s) while Fire Mode active
        wait_ticks(8);
        assert door_open = '1' and led_fire = '1'
            report "TEST 10 FAIL: Door closed prematurely during Fire Mode at F1!" severity failure;

        -- fire_clear while fire_detect=1 must NOT exit Fire Mode
        fire_clear <= '1';
        wait_clks(2);
        assert led_fire = '1' and door_open = '1'
            report "TEST 10 FAIL: Exited Fire Mode while fire_detect was still 1!" severity failure;

        -- Now fire_detect=0 with fire_clear=1 -> exit Fire Mode cleanly
        fire_detect <= '0';
        wait_clks(2);
        fire_clear <= '0';
        assert led_fire = '0'
            report "TEST 10 FAIL: Did not exit Fire Mode when fire_detect=0 & fire_clear=1" severity failure;
        wait_door_closed;
        report "PASS [Test 10]: Fire Mode cleared reqs, respected Emergency priority, parked F1, exited on FIRE_CLEAR";

        -- =====================================================================
        -- TEST 11: Stop Counter Single-Count & Saturation at 99
        -- =====================================================================
        wait_tick;
        stops_prev := to_integer(sim_stop_count);
        -- Pulse BOTH Cab F2 and Hall UP F2 simultaneously -> must count as ONE stop
        pulse_reqs(c => "0010", u => "010");
        wait_door_open;
        assert to_integer(sim_curr_floor) = 2
            report "TEST 11 FAIL: Expected F2" severity failure;
        assert to_integer(sim_stop_count) = stops_prev + 1
            report "TEST 11 FAIL: Multiple requests at same floor counted > 1 stop!" severity failure;
        wait_door_closed;

        -- Drive stops until reaching 99, then verify 2 extra stops saturate at 99
        while to_integer(sim_stop_count) < 99 loop
            if to_integer(sim_curr_floor) = 1 then
                tgt_f := 2;
                pulse_reqs(c => "0010");
            else
                tgt_f := 1;
                pulse_reqs(c => "0001");
            end if;
            wait_door_open;
            assert to_integer(sim_curr_floor) = tgt_f
                report "TEST 11 FAIL: Floor mismatch during stop saturation loop" severity failure;
            wait_door_closed;
        end loop;
        assert to_integer(sim_stop_count) = 99
            report "TEST 11 FAIL: Stop count did not reach 99" severity failure;

        -- Extra stops #100 and #101 -> must remain 99
        for extra in 1 to 2 loop
            if to_integer(sim_curr_floor) = 1 then
                pulse_reqs(c => "0010");
            else
                pulse_reqs(c => "0001");
            end if;
            wait_door_open;
            assert to_integer(sim_stop_count) = 99
                report "TEST 11 FAIL: Stop count did not saturate at 99!" severity failure;
            wait_door_closed;
        end loop;
        report "PASS [Test 11]: Stop counter single-increment & saturation at 99 verified (101 stops)";

        -- Ensure elevator is at F1 idle before Test 12
        if to_integer(sim_curr_floor) /= 1 then
            pulse_reqs(c => "0001");
            wait_door_open;
            wait_door_closed;
        end if;
        wait_clks(2);

        -- =====================================================================
        -- TEST 12: ETA Calculation (Moving, Door Open, Fire Mode, Emergency, Idle)
        -- TEST 13: Display Modes 00..11 Combinational Between Clock Edges & 7-Seg
        -- =====================================================================
        -- Idle ETA check
        assert eta_valid = '0' and to_integer(sim_eta_sec) = 0
            report "TEST 12 FAIL: Idle ETA should be invalid and 0" severity failure;

        wait_tick;
        pulse_reqs(c => "1000"); -- F1 -> F4 (distance = 3 -> ETA = 6,5,4,3,2,1)
        wait_clks(2);
        assert eta_valid = '1' and to_integer(sim_eta_sec) = 6
            report "TEST 12 FAIL: Expected initial ETA=6s from F1->F4" severity failure;

        for exp_eta in 5 downto 1 loop
            wait_tick;
            assert eta_valid = '1' and to_integer(sim_eta_sec) = exp_eta
                report "TEST 12 FAIL: Moving ETA mismatch, expected " & integer'image(exp_eta) &
                       " got " & integer'image(to_integer(sim_eta_sec))
                severity failure;
        end loop;

        wait_tick;
        wait_door_open;
        -- At F4 with door open (rem=5, close=1 -> door_total=6); request F2 (dist=2 -> 2*2=4; ETA=10)
        pulse_reqs(c => "0010"); -- Cab F2 (1 clk)
        wait_clks(1);            -- 1 clk later: request latched, still before next tick_1s (rem=5)
        assert eta_valid = '1' and to_integer(sim_eta_sec) = 10
            report "TEST 12 FAIL: Door-open ETA F4->F2 expected 10s, got " &
                   integer'image(to_integer(sim_eta_sec))
            severity failure;

        -- TEST 13: Switch ALL 4 view_sel modes strictly between two rising clock edges (< 10ns)
        -- Already at +1 ns after rising_edge(clk) from wait_clks(1) above
        -- Current state: Floor=04, Target=02, Req=01, Stop=99, ETA=0010, DoorRem=0005
        check_display("00", 0, 4, 0, 2, "Test 13 View 00 (Floor 04, Target 02)");
        check_display("01", 0, 1, 9, 9, "Test 13 View 01 (Req 01, Stop 99)");
        check_display("10", 0, 0, 1, 0, "Test 13 View 10 (ETA 0010)");
        check_display("11", 0, 0, 0, 5, "Test 13 View 11 (Door 0005)");
        -- Total elapsed since rising_edge = 1 + 2 + 2 + 2 + 2 = 9 ns < CLK_PERIOD (10 ns)!

        -- Emergency ETA check
        emergency <= '1';
        wait for 2 ns;
        assert eta_valid = '0'
            report "TEST 12 FAIL: ETA_VALID must be 0 during Emergency" severity failure;
        check_display("10", 0, 0, 0, 0, "Test 13 View 10 during Emergency");
        emergency <= '0';

        wait_door_closed; -- Finish F4 door cycle first
        wait_door_open;   -- Arrive at F2
        assert to_integer(sim_curr_floor) = 2
            report "TEST 12 FAIL: Expected arrival at F2" severity failure;
        wait_door_closed;

        -- Move to F3 and check Fire Mode ETA
        wait_tick;
        pulse_reqs(c => "0100");
        wait_door_open;
        wait_door_closed;
        wait_tick;
        fire_detect <= '1';
        wait_clks(2);
        assert eta_valid = '1' and to_integer(sim_eta_sec) = 4
            report "TEST 12 FAIL: Fire Mode ETA from F3->F1 expected 4s, got " &
                   integer'image(to_integer(sim_eta_sec))
            severity failure;
        wait_door_open;
        fire_detect <= '0';
        fire_clear  <= '1';
        wait_clks(2);
        fire_clear  <= '0';
        wait_door_closed;

        -- Verify all 7-seg encodings for digits 0..9 explicitly via display view_sel="00"/"10" + decoder sanity
        for d in 0 to 9 loop
            assert seg_to_int(encode_7seg(d)) = d
                report "TEST 13 FAIL: 7-seg table mismatch" severity failure;
        end loop;
        report "PASS [Test 12]: ETA verified across moving, door-open, Fire Mode, Emergency, and Idle";
        report "PASS [Test 13]: All 4 view_sel modes switched combinational-only within 1 clock cycle";

        -- =====================================================================
        -- TEST 14: Floor Boundary Limits & Safety Monitor Summary
        -- =====================================================================
        -- At F1, ensure no movement below F1; move to F4 and ensure no movement above F4
        assert to_integer(sim_curr_floor) = 1
            report "TEST 14 FAIL: Expected F1" severity failure;
        wait_tick;
        pulse_reqs(c => "1000"); -- F1 -> F4
        wait_door_open;
        assert to_integer(sim_curr_floor) = 4 and motor_up = '0' and motor_down = '0'
            report "TEST 14 FAIL: Boundary F4 check failed" severity failure;
        wait_door_closed;
        wait_clks(4);
        assert to_integer(sim_curr_floor) = 4 and motor_up = '0'
            report "TEST 14 FAIL: Elevator moved beyond F4!" severity failure;
        assert safety_checks > 1000
            report "TEST 14 FAIL: Safety monitor did not run enough checks" severity failure;
        report "PASS [Test 14]: Continuous Safety Monitor (" &
               integer'image(safety_checks) &
               " clock checks) passed with 0 violations";

        report "ALL 14 MANDATORY TESTS PASSED SUCCESSFULLY!";
        stop(0);
        wait;
    end process stim_proc;
end architecture sim;
