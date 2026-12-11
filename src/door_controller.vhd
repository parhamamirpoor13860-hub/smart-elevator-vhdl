library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity door_controller is
    generic (
        DOOR_OPEN_SEC  : positive := 5;
        DOOR_CLOSE_SEC : positive := 1
    );
    port (
        clk                : in  std_logic;
        rst                : in  std_logic;
        tick_1s            : in  std_logic;
        emergency_active   : in  std_logic;
        open_cmd           : in  std_logic;
        fire_hold_open     : in  std_logic;
        fire_force_close   : in  std_logic;
        obstacle_sensor    : in  std_logic;
        door_open          : out std_logic;
        door_closing       : out std_logic;
        door_closed        : out std_logic;
        door_open_rem_sec  : out unsigned(7 downto 0);
        door_total_rem_sec : out unsigned(7 downto 0)
    );
end entity door_controller;

architecture behavioral of door_controller is
    type door_state_t is (ST_DOOR_CLOSED, ST_DOOR_OPEN, ST_DOOR_CLOSING);
    signal state       : door_state_t := ST_DOOR_CLOSED;
    signal open_timer  : natural range 0 to DOOR_OPEN_SEC  := 0;
    signal close_timer : natural range 0 to DOOR_CLOSE_SEC := 0;
begin
    process (clk) is
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state       <= ST_DOOR_CLOSED;
                open_timer  <= 0;
                close_timer <= 0;
            elsif emergency_active = '0' then
                case state is
                    when ST_DOOR_CLOSED =>
                        if open_cmd = '1' or fire_hold_open = '1' then
                            state       <= ST_DOOR_OPEN;
                            close_timer <= 0;
                            if fire_hold_open = '1' then
                                open_timer <= 0;
                            else
                                open_timer <= DOOR_OPEN_SEC;
                            end if;
                        end if;

                    when ST_DOOR_OPEN =>
                        if fire_hold_open = '1' then
                            open_timer <= 0;
                        elsif fire_force_close = '1' then
                            state       <= ST_DOOR_CLOSING;
                            open_timer  <= 0;
                            close_timer <= DOOR_CLOSE_SEC;
                        elsif open_cmd = '1' then
                            open_timer <= DOOR_OPEN_SEC;
                        elsif open_timer = 0 then
                            -- Immediately begin closing once fire_hold_open releases
                            state       <= ST_DOOR_CLOSING;
                            close_timer <= DOOR_CLOSE_SEC;
                        elsif tick_1s = '1' then
                            if open_timer > 1 then
                                open_timer <= open_timer - 1;
                            else
                                open_timer  <= 0;
                                state       <= ST_DOOR_CLOSING;
                                close_timer <= DOOR_CLOSE_SEC;
                            end if;
                        end if;

                    when ST_DOOR_CLOSING =>
                        if fire_hold_open = '1' then
                            state       <= ST_DOOR_OPEN;
                            open_timer  <= 0;
                            close_timer <= 0;
                        elsif obstacle_sensor = '1' or open_cmd = '1' then
                            state       <= ST_DOOR_OPEN;
                            open_timer  <= DOOR_OPEN_SEC;
                            close_timer <= 0;
                        elsif tick_1s = '1' then
                            if close_timer > 1 then
                                close_timer <= close_timer - 1;
                            else
                                close_timer <= 0;
                                state       <= ST_DOOR_CLOSED;
                            end if;
                        end if;
                end case;
            end if;
        end if;
    end process;

    door_open    <= '1' when state = ST_DOOR_OPEN else '0';
    door_closing <= '1' when state = ST_DOOR_CLOSING else '0';
    door_closed  <= '1' when state = ST_DOOR_CLOSED else '0';

    door_open_rem_sec <= to_unsigned(open_timer, 8) when state = ST_DOOR_OPEN else (others => '0');

    door_total_rem_sec <= to_unsigned(open_timer + DOOR_CLOSE_SEC, 8) when (state = ST_DOOR_OPEN and fire_hold_open = '0') else
                          to_unsigned(close_timer, 8) when state = ST_DOOR_CLOSING else
                          (others => '0');
end architecture behavioral;
