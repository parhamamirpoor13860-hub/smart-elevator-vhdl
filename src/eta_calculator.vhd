library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity eta_calculator is
    generic (
        TRAVEL_SEC : positive := 2
    );
    port (
        curr_floor         : in  unsigned(2 downto 0);
        target_floor       : in  unsigned(2 downto 0);
        target_valid       : in  std_logic;
        is_moving          : in  std_logic;
        move_rem_sec       : in  unsigned(7 downto 0);
        door_closed        : in  std_logic;
        door_total_rem_sec : in  unsigned(7 downto 0);
        emergency_active   : in  std_logic;
        fire_active        : in  std_logic;
        eta_sec            : out unsigned(13 downto 0);
        eta_valid          : out std_logic
    );
end entity eta_calculator;

architecture behavioral of eta_calculator is
begin
    process (all) is
        variable eff_valid  : boolean;
        variable eff_target : integer range 0 to 4;
        variable cf         : integer range 0 to 7;
        variable dist       : natural range 0 to 4;
        variable eta_val    : natural;
    begin
        eta_valid <= '0';
        eta_sec   <= (others => '0');

        cf         := to_integer(curr_floor) when not is_x(std_logic_vector(curr_floor)) else 0;
        eff_valid  := false;
        eff_target := 0;

        if emergency_active = '0' and cf >= 1 and cf <= 4 then
            if fire_active = '1' then
                if cf > 1 then
                    eff_valid  := true;
                    eff_target := 1;
                end if;
            elsif target_valid = '1' and not is_x(std_logic_vector(target_floor)) then
                if to_integer(target_floor) >= 1 and to_integer(target_floor) <= 4 then
                    eff_valid  := true;
                    eff_target := to_integer(target_floor);
                end if;
            end if;
        end if;

        if eff_valid then
            eta_valid <= '1';
            if eff_target >= cf then
                dist := eff_target - cf;
            else
                dist := cf - eff_target;
            end if;

            if is_moving = '1' then
                if dist >= 1 then
                    eta_val := to_integer(move_rem_sec) + (dist - 1) * TRAVEL_SEC;
                else
                    eta_val := 0;
                end if;
            else
                if door_closed = '0' then
                    eta_val := to_integer(door_total_rem_sec) + dist * TRAVEL_SEC;
                else
                    eta_val := dist * TRAVEL_SEC;
                end if;
            end if;

            if eta_val > 9999 then
                eta_val := 9999;
            end if;
            eta_sec <= to_unsigned(eta_val, 14);
        end if;
    end process;
end architecture behavioral;
