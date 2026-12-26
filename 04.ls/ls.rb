#!/usr/bin/env ruby
# frozen_string_literal: true

require 'optparse'
require 'etc'
require 'date'
require 'debug'

FILE_TYPES = {
  '10' => '-',
  '4' => 'd',
  '2' => 'c',
  '6' => 'b',
  '1' => 'p',
  '12' => 'l',
  '14' => 's',
  '16' => 'w'
}.freeze

PERMISSIONS = {
  '0' => '---',
  '1' => '--x',
  '2' => '-w-',
  '3' => '-wx',
  '4' => 'r--',
  '5' => 'r-x',
  '6' => 'rw-',
  '7' => 'rwx'
}.freeze

def ls(target_dir, options)
  files = Dir.glob('*', base: target_dir).sort
  Dir.entries(target_dir)
  listed_files = listed_files(files, target_dir, options)
  return if listed_files.empty?
  options[:long_format] == true ? long_format_print(listed_files, target_dir) : default_print(listed_files)
end

def listed_files(files, target_dir, options)
  sorted_files = options[:show_all] == true ? Dir.entries(target_dir).sort : Dir.glob('*', base: target_dir).sort
  listed_files = options[:sort_reverse] == true ? sorted_files.reverse : sorted_files
  listed_files
end

def default_print(files)
  tab_space = 8
  max_str_length = files.map { |file| str_length(file) }.max
  max_display_width = (max_str_length + 1).ceildiv(tab_space) * tab_space
  display_columns = 3
  display_rows = files.count.ceildiv(display_columns)
  print_file_names(files, display_rows, display_columns, max_display_width)
end

def long_format_print(files, target_dir)
  file_stats = files.map do |file|
    path = File.join(target_dir, file)
    { name: file, stat: File.lstat(path) }
  end

  total = file_stats.sum { |file_stat| file_stat[:stat].blocks }
  file_details = get_file_details(target_dir, file_stats)

  puts "total #{total}"
  column_widths = max_column_widths(file_details)
  output_lines = file_details.map do |file|
    mode = file[:mode]
    link_count = file[:link_count].to_s.rjust(column_widths[:link_count])
    user_name = file[:user_name].ljust(column_widths[:user_name])
    group_name = file[:group_name].ljust(column_widths[:group_name])
    size = file[:size].to_s.rjust(column_widths[:size])
    modified_time = file[:modified_time].ljust(column_widths[:modified_time])
    name = file[:name]
    "#{mode}  #{link_count} #{user_name}  #{group_name}  #{size} #{modified_time} #{name}"
  end
  puts output_lines
end

def print_file_names(files, display_rows, display_columns, display_width)
  display_rows.times do |row|
    display_columns.times do |column|
      index = row + (display_rows * column)
      file = files[index]
      next if file.nil?

      space_count = display_width - str_length(file)
      print file
      print(' ' * space_count) if column < (display_columns - 1)
    end
    puts
  end
end

def str_length(str)
  width = 0
  half_width = /\A[ -~｡-ﾟ]\z/
  str.each_char do |char|
    width += char.match?(half_width) ? 1 : 2
  end
  width
end

def file_mode(stat)
  stat_mode = stat.mode.to_s(8)
  file_type_num = stat_mode.slice(0..-5)
  file_type = FILE_TYPES.fetch(file_type_num, '?')
  perm_nums = stat_mode.slice(-3..-1).chars
  file_permission = perm_nums.map { |perm_num| PERMISSIONS[perm_num] }.join
  "#{file_type}#{file_permission}"
end

def get_file_details(target_dir, file_stats)
  file_stats.map do |file_stat|
    {
      mode: file_mode(file_stat[:stat]),
      link_count: file_stat[:stat].nlink,
      user_name: Etc.getpwuid(file_stat[:stat].uid).name,
      group_name: Etc.getgrgid(file_stat[:stat].gid).name,
      size: file_stat[:stat].size,
      modified_time: format_modified_time(file_stat[:stat].mtime),
      name: format_file_name(target_dir, file_stat[:name])
    }
  end
end

def max_column_widths(file_details)
  {
    link_count: file_details.map { |detail| detail[:link_count].to_s.length }.max,
    user_name: file_details.map { |detail| detail[:user_name].to_s.length }.max,
    group_name: file_details.map { |detail| detail[:group_name].to_s.length }.max,
    size: file_details.map { |detail| detail[:size].to_s.length }.max,
    modified_time: file_details.map { |detail| detail[:modified_time].to_s.length }.max
  }
end

def format_modified_time(mtime)
  if Time.now.to_date - 182 >= mtime.to_date
    mtime.strftime('%b %e  %Y')
  else
    mtime.strftime('%b %e %H:%M')
  end
end

def format_file_name(target_dir, file_name)
  if File.symlink?(File.join(target_dir, file_name))
    "#{file_name} -> #{File.readlink(File.join(target_dir, file_name))}"
  else
    file_name
  end
end

opt = OptionParser.new
options = {show_all: false, sort_reverse: false, long_format: false}

opt.on('-a') { |v| options[:show_all] = v }
opt.on('-r') { |v| options[:sort_reverse] = v }
opt.on('-l') { |v| options[:long_format] = v }
paths = opt.parse(ARGV)
ls(paths.empty? ? '.' : paths[0], options)
