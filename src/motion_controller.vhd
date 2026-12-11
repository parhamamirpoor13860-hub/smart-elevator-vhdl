library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.elevator_pkg.all;

entity motion_controller is
    generic (
        TRAVEL_SEC : positive := 2
    );
    port (
        clk              : in  std_logic;
        rst              : in  std_logic;
        tick_1s          : in  std_logic;
        emergency_active : in  std_logic;
        fire_active      : in  std_logic;
        door_closed      : in  std_logic;
        door_open        : in  std_logic;
        target_valid     : in  std_logic;
        target_floor     : in  unsigned(2 downto 0);
        next_dir         : in  std_logic_vector(1 downto 0);
        serve_here       : in  std_logic;
        cab_reg          : in  std_logic_vector(3 downto 0);
        up_reg           : in  std_logic_vector(2 downto 0);
        dn_reg           : in  std_logic_vector(2 downto 0);
        curr_floor       : out unsigned(2 downto 0);
        curr_dir         : out std_logic_vector(1 downto 0);
        is_moving        : out std_logic;
        move_rem_sec     : out unsigned(7 downto 0);
        motor_up         : out std_logic;
        motor_down       : out std_logic;
        door_open_cmd    : out std_logic;
        fire_hold_open   : out std_logic;
        fire_force_close : out std_logic;
        stop_inc         : out std_logic;
        clear_en         : out std_logic;
        clear_floor      : out unsigned(2 downto 0);
        clear_cab        : out std_logic;
        clear_up         : out std_logic;
        clear_dn         : out std_logic;
        led_dir_up       : out std_logic;
        led_dir_down     : out std_logic
    );
end entity motion_controller;

architecture behavioral of motion_controller is
    type motion_state_t is (
        ST_IDLE,
        ST_MOVING_UP,
        ST_MOVING_DOWN,
        ST_DOOR_START,
        ST_DOOR_WAIT,
        ST_FIRE_PARK_START,
        ST_FIRE_PARKED
    );

    signal state      : motion_state_t := ST_IDLE;
    signal floor_r    : natural range 1 to 4 := 1;
    signal dir_r      : std_logic_vector(1 downto 0) := DIR_IDLE;
    signal move_timer : natural range 0 to TRAVEL_SEC := 0;
begin
    process (clk) is
        function has_above(
            f   : natural;
            cab : std_logic_vector(3 downto 0);
            up  : std_logic_vector(2 downto 0);
            dn  : std_logic_vector(2 downto 0)
        ) return boolean is
        begin
            for k in 1 to 4 loop
                if k > f then
                    if cab(k - 1) = '1' then
                        return true;
                    end if;
                    if k <= 3 and up(k - 1) = '1' then
                        return true;
                    end if;
                    if k >= 2 and dn(k - 2) = '1' then
                        return true;
                    end if;
                end if;
            end loop;
            return false;
        end function has_above;

        function has_below(
            f   : natural;
            cab : std_logic_vector(3 downto 0);
            up  : std_logic_vector(2 downto 0);
            dn  : std_logic_vector(2 downto 0)
        ) return boolean is
        begin
            for k in 1 to 4 loop
                if k < f then
                    if cab(k - 1) = '1' then
                        return true;
                    end if;
                    if k <= 3 and up(k - 1) = '1' then
                        return true;
                    end if;
                    if k >= 2 and dn(k - 2) = '1' then
                        return true;
                    end if;
                end if;
            end loop;
            return false;
        end function has_below;

        procedure issue_serve(
            constant f : in natural;
            constant d : in std_logic_vector(1 downto 0)
        ) is
            variable up_here : std_logic;
            variable dn_here : std_logic;
            variable above_v : boolean;
            variable below_v : boolean;
        begin
            if f <= 3 then
                up_here := up_reg(f - 1);
            else
                up_here := '0';
            end if;
            if f >= 2 then
                dn_here := dn_reg(f - 2);
            else
                dn_here := '0';
            end if;
            above_v := has_above(f, cab_reg, up_reg, dn_reg);
            below_v := has_below(f, cab_reg, up_reg, dn_reg);

            clear_en    <= '1';
            clear_floor <= to_unsigned(f, 3);
            clear_cab   <= '1';
            stop_inc    <= '1';
            state       <= ST_DOOR_START;
            move_timer  <= 0;

            if d = DIR_UP then
                clear_up <= '1';
                if f = 4 or (up_here = '0' and not above_v) then
                    clear_dn <= '1';
                    if below_v then
                        dir_r <= DIR_DOWN;
                    else
                        dir_r <= DIR_IDLE;
                    end if;
                else
                    clear_dn <= '0';
                    dir_r    <= DIR_UP;
                end if;
            elsif d = DIR_DOWN then
                clear_dn <= '1';
                if f = 1 or (dn_here = '0' and not below_v) then
                    clear_up <= '1';
                    if above_v then
                        dir_r <= DIR_UP;
                    else
                        dir_r <= DIR_IDLE;
                    end if;
                else
                    clear_up <= '0';
                    dir_r    <= DIR_DOWN;
                end if;
            else -- DIR_IDLE same-floor serve
                if up_here = '1' then
                    clear_up <= '1';
                    clear_dn <= '0';
                    dir_r    <= DIR_UP;
                elsif dn_here = '1' then
                    clear_up <= '0';
                    clear_dn <= '1';
                    dir_r    <= DIR_DOWN;
                else
                    clear_up <= '0';
                    clear_dn <= '0';
                    dir_r    <= DIR_IDLE;
                end if;
            end if;
        end procedure issue_serve;

        variable new_f : natural range 1 to 4;
    begin
        if rising_edge(clk) then
            -- Default single-cycle pulse outputs
            stop_inc    <= '0';
            clear_en    <= '0';
            clear_floor <= to_unsigned(floor_r, 3);
            clear_cab   <= '0';
            clear_up    <= '0';
            clear_dn    <= '0';

            if rst = '1' then
                state      <= ST_IDLE;
                floor_r    <= 1;
                dir_r      <= DIR_IDLE;
                move_timer <= 0;
            elsif emergency_active = '0' then
                case state is
                    when ST_IDLE =>
                        dir_r      <= DIR_IDLE;
                        move_timer <= 0;
                        if fire_active = '1' then
                            if floor_r > 1 then
                                if door_closed = '1' then
                                    state      <= ST_MOVING_DOWN;
                                    dir_r      <= DIR_DOWN;
                                    move_timer <= TRAVEL_SEC;
                                end if;
                            else
                                state    <= ST_FIRE_PARK_START;
                                stop_inc <= '1';
                            end if;
                        elsif door_closed = '1' then
                            if serve_here = '1' then
                                issue_serve(floor_r, DIR_IDLE);
                            elsif target_valid = '1' then
                                if target_floor > to_unsigned(floor_r, 3) and floor_r < 4 then
                                    state      <= ST_MOVING_UP;
                                    dir_r      <= DIR_UP;
                                    move_timer <= TRAVEL_SEC;
                                elsif target_floor < to_unsigned(floor_r, 3) and floor_r > 1 then
                                    state      <= ST_MOVING_DOWN;
                                    dir_r      <= DIR_DOWN;
                                    move_timer <= TRAVEL_SEC;
                                end if;
                            end if;
                        end if;

                    when ST_MOVING_UP =>
                        if fire_active = '1' then
                            if floor_r > 1 then
                                state      <= ST_MOVING_DOWN;
                                dir_r      <= DIR_DOWN;
                                move_timer <= TRAVEL_SEC;
                            else
                                state      <= ST_FIRE_PARK_START;
                                dir_r      <= DIR_IDLE;
                                move_timer <= 0;
                                stop_inc   <= '1';
                            end if;
                        elsif tick_1s = '1' then
                            if move_timer > 1 then
                                move_timer <= move_timer - 1;
                            else
                                if floor_r < 4 then
                                    new_f := floor_r + 1;
                                else
                                    new_f := 4;
                                end if;
                                floor_r <= new_f;

                                if (target_valid = '1' and new_f = to_integer(target_floor)) or (new_f = 4) then
                                    issue_serve(new_f, DIR_UP);
                                elsif target_valid = '1' and new_f < to_integer(target_floor) then
                                    move_timer <= TRAVEL_SEC;
                                else
                                    state      <= ST_IDLE;
                                    dir_r      <= DIR_IDLE;
                                    move_timer <= 0;
                                end if;
                            end if;
                        end if;

                    when ST_MOVING_DOWN =>
                        if tick_1s = '1' then
                            if move_timer > 1 then
                                move_timer <= move_timer - 1;
                            else
                                if floor_r > 1 then
                                    new_f := floor_r - 1;
                                else
                                    new_f := 1;
                                end if;
                                floor_r <= new_f;

                                if fire_active = '1' then
                                    if new_f = 1 then
                                        state      <= ST_FIRE_PARK_START;
                                        dir_r      <= DIR_IDLE;
                                        move_timer <= 0;
                                        stop_inc   <= '1';
                                    else
                                        move_timer <= TRAVEL_SEC;
                                    end if;
                                elsif (target_valid = '1' and new_f = to_integer(target_floor)) or (new_f = 1) then
                                    issue_serve(new_f, DIR_DOWN);
                                elsif target_valid = '1' and new_f > to_integer(target_floor) then
                                    move_timer <= TRAVEL_SEC;
                                else
                                    state      <= ST_IDLE;
                                    dir_r      <= DIR_IDLE;
                                    move_timer <= 0;
                                end if;
                            end if;
                        end if;

                    when ST_DOOR_START =>
                        state <= ST_DOOR_WAIT;

                    when ST_DOOR_WAIT =>
                        if fire_active = '1' and floor_r = 1 and door_open = '1' then
                            -- Already open at Floor 1; hold open without double-counting stop
                            state <= ST_FIRE_PARKED;
                            dir_r <= DIR_IDLE;
                        elsif door_closed = '1' then
                            if fire_active = '1' then
                                if floor_r > 1 then
                                    state      <= ST_MOVING_DOWN;
                                    dir_r      <= DIR_DOWN;
                                    move_timer <= TRAVEL_SEC;
                                else
                                    state    <= ST_FIRE_PARK_START;
                                    dir_r    <= DIR_IDLE;
                                    stop_inc <= '1';
                                end if;
                            elsif serve_here = '1' then
                                issue_serve(floor_r, next_dir);
                            elsif target_valid = '1' then
                                if target_floor > to_unsigned(floor_r, 3) and floor_r < 4 then
                                    state      <= ST_MOVING_UP;
                                    dir_r      <= DIR_UP;
                                    move_timer <= TRAVEL_SEC;
                                elsif target_floor < to_unsigned(floor_r, 3) and floor_r > 1 then
                                    state      <= ST_MOVING_DOWN;
                                    dir_r      <= DIR_DOWN;
                                    move_timer <= TRAVEL_SEC;
                                else
                                    state <= ST_IDLE;
                                    dir_r <= DIR_IDLE;
                                end if;
                            else
                                state <= ST_IDLE;
                                dir_r <= DIR_IDLE;
                            end if;
                        end if;

                    when ST_FIRE_PARK_START =>
                        state <= ST_FIRE_PARKED;
                        dir_r <= DIR_IDLE;

                    when ST_FIRE_PARKED =>
                        dir_r <= DIR_IDLE;
                        if fire_active = '0' then
                            state <= ST_DOOR_WAIT;
                        end if;
                end case;
            end if;
        end if;
    end process;

    curr_floor   <= to_unsigned(floor_r, 3);
    curr_dir     <= dir_r;
    is_moving    <= '1' when (state = ST_MOVING_UP or state = ST_MOVING_DOWN) else '0';
    move_rem_sec <= to_unsigned(move_timer, 8) when (state = ST_MOVING_UP or state = ST_MOVING_DOWN) else (others => '0');

    -- Hard hardware safety interlocks
    motor_up   <= '1' when (state = ST_MOVING_UP   and emergency_active = '0' and door_closed = '1' and floor_r < 4) else '0';
    motor_down <= '1' when (state = ST_MOVING_DOWN and emergency_active = '0' and door_closed = '1' and floor_r > 1) else '0';

    door_open_cmd    <= '1' when ((state = ST_DOOR_START or state = ST_FIRE_PARK_START) and emergency_active = '0') else '0';
    fire_hold_open   <= '1' when ((state = ST_FIRE_PARK_START or state = ST_FIRE_PARKED) and fire_active = '1') else '0';
    fire_force_close <= '1' when (fire_active = '1' and floor_r > 1 and door_closed = '0') else '0';

    led_dir_up   <= '1' when (dir_r = DIR_UP   and state /= ST_IDLE and state /= ST_FIRE_PARKED) else '0';
    led_dir_down <= '1' when (dir_r = DIR_DOWN and state /= ST_IDLE and state /= ST_FIRE_PARKED) else '0';
end architecture behavioral;
