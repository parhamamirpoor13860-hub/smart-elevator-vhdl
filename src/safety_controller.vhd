library ieee;
use ieee.std_logic_1164.all;

entity safety_controller is
    port (
        clk              : in  std_logic;
        rst              : in  std_logic;
        emergency_in     : in  std_logic;
        fire_detect      : in  std_logic;
        fire_clear       : in  std_logic;
        emergency_active : out std_logic;
        fire_active      : out std_logic;
        led_emergency    : out std_logic;
        led_fire         : out std_logic
    );
end entity safety_controller;

architecture behavioral of safety_controller is
    signal fire_reg : std_logic := '0';
begin
    process (clk) is
    begin
        if rising_edge(clk) then
            if rst = '1' then
                fire_reg <= '0';
            else
                if fire_detect = '1' then
                    fire_reg <= '1';
                elsif fire_clear = '1' then
                    -- Only exits when fire_detect = '0' AND fire_clear = '1'
                    fire_reg <= '0';
                end if;
            end if;
        end if;
    end process;

    emergency_active <= emergency_in;
    led_emergency    <= emergency_in;
    fire_active      <= fire_reg;
    led_fire         <= fire_reg;
end architecture behavioral;
