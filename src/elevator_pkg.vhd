library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package elevator_pkg is
    constant DIR_IDLE : std_logic_vector(1 downto 0) := "00";
    constant DIR_UP   : std_logic_vector(1 downto 0) := "01";
    constant DIR_DOWN : std_logic_vector(1 downto 0) := "10";

    constant FLOOR_MIN : natural := 1;
    constant FLOOR_MAX : natural := 4;

    constant MAX_STOPS : natural := 99;
end package elevator_pkg;
